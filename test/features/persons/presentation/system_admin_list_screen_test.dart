import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/persons/presentation/system_admin_list_screen.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockPersonRepository extends Mock implements PersonRepository {}

const _ada = PersonSummary(
  id: 'admin-1',
  name: 'Ada',
  email: 'ada@example.com',
);

envelope.Page<PersonSummary> _page({
  List<PersonSummary> items = const <PersonSummary>[_ada],
  int pageNumber = 1,
  int totalPages = 1,
}) => envelope.Page<PersonSummary>(
  items: items,
  pageNumber: pageNumber,
  pageSize: 20,
  totalItems: items.length,
  totalPages: totalPages,
);

const Size _expanded = Size(1400, 900);

void main() {
  late _MockPersonRepository repository;
  late InMemoryTokenStore store;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = _expanded,
    ThemeData? theme,
  }) async {
    router = GoRouter(
      initialLocation: '/system-admins',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('home')),
        ),
        // Nested as the app's own router is (#156).
        GoRoute(
          path: '/system-admins',
          builder: (context, state) => const SystemAdminListScreen(),
          routes: <RouteBase>[
            GoRoute(
              path: ':personId',
              builder: (context, state) => Scaffold(
                body: Text('person ${state.pathParameters['personId']}'),
              ),
            ),
          ],
        ),
      ],
    );

    await pumpApp(
      tester,
      router: router,
      size: size,
      theme: theme,
      store: store,
      token: testToken(testJwt(sub: 'admin-9')),
      overrides: <Override>[
        personRepositoryProvider.overrideWithValue(repository),
      ],
    );
  }

  void answerWith(Result<envelope.Page<PersonSummary>> result) {
    when(
      () => repository.listSystemAdmins(
        name: any(named: 'name'),
        email: any(named: 'email'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockPersonRepository();
    store = InMemoryTokenStore();
  });

  testWidgets('GivenAdmins_WhenOpenedWide_ThenATableShowsNameAndEmail', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<PersonSummary>>(_page()));

    // When
    await pump(tester);

    // Then
    expect(find.text('System Admins'), findsWidgets);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(
      find.text(
        'System Admins can administer every scope. Deleted and '
        'restricted accounts are not listed.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenTheSignedInAdmin_WhenListed_ThenTheirRowIsMarked', (
    tester,
  ) async {
    // Given
    answerWith(
      Success<envelope.Page<PersonSummary>>(
        _page(
          items: const <PersonSummary>[
            PersonSummary(id: 'admin-9', name: 'Me', email: 'me@example.com'),
          ],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Me (you)'), findsOneWidget);
  });

  testWidgets('GivenAdmins_WhenARowIsTapped_ThenTheirPageOpens', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<PersonSummary>>(_page()));
    await pump(tester);

    // When
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('person admin-1'), findsOneWidget);
    expect(router.state.uri.path, '/system-admins/admin-1');
  });

  // #156 — Back from a person page returns to the listing, read again in case
  // the person was changed or deleted there.
  testWidgets('GivenAPersonOpened_WhenSystemBackIsPressed_ThenTheListShows', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<PersonSummary>>(_page()));
    await pump(tester);
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();

    // When
    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(handled, isTrue);
    expect(find.text('person admin-1'), findsNothing);
    expect(find.text('Ada'), findsOneWidget);
    verify(
      () => repository.listSystemAdmins(
        name: any(named: 'name'),
        email: any(named: 'email'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).called(2);
  });

  testWidgets('GivenANameTyped_WhenSearchIsPressed_ThenItIsSent', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<PersonSummary>>(_page()));
    await pump(tester);

    // When
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by name'),
      'Ada',
    );
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.listSystemAdmins(
        name: 'Ada',
        email: '',
        pageNumber: 1,
        pageSize: any(named: 'pageSize'),
      ),
    ).called(1);
  });

  testWidgets('GivenAFilterWithNoMatches_WhenShown_ThenClearFiltersIsOffered', (
    tester,
  ) async {
    // Given
    answerWith(
      Success<envelope.Page<PersonSummary>>(
        _page(items: const <PersonSummary>[]),
      ),
    );
    await pump(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by name'),
      'Zed',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Then
    expect(find.text('No System Admins match.'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);
  });

  testWidgets('GivenNobodyAndNoFilter_WhenShown_ThenTheEmptyStateShows', (
    tester,
  ) async {
    // Given
    answerWith(
      Success<envelope.Page<PersonSummary>>(
        _page(items: const <PersonSummary>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('No System Admins.'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);
  });

  testWidgets('GivenA403_WhenOpened_ThenTheForbiddenStateShows', (
    tester,
  ) async {
    // Given
    answerWith(
      const FailureResult<envelope.Page<PersonSummary>>(
        Failure(kind: FailureKind.forbidden, errors: <String>['No.']),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Not available for your role'), findsOneWidget);
    expect(find.text('Back to Home'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('GivenAServerFailure_WhenOpened_ThenRetryIsOffered', (
    tester,
  ) async {
    // Given
    answerWith(
      const FailureResult<envelope.Page<PersonSummary>>(
        Failure(kind: FailureKind.server, errors: <String>['Boom.']),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Boom.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  for (final size in <Size>[const Size(360, 640), _expanded]) {
    testWidgets(
      'GivenALongName_WhenShownAt${size.width.toInt()}_ThenNothingOverflows',
      (tester) async {
        // Given
        answerWith(
          Success<envelope.Page<PersonSummary>>(
            _page(
              items: <PersonSummary>[
                PersonSummary(
                  id: 'admin-1',
                  name: 'A' * 200,
                  email: 'ada@example.com',
                ),
              ],
            ),
          ),
        );

        // When
        await pump(tester, size: size);

        // Then
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenAdmins_WhenOpenedWide_ThenTheSearchTheNoteAndTheTableShareALeftEdge',
    (tester) async {
      // Given
      answerWith(Success<envelope.Page<PersonSummary>>(_page()));

      // When
      await pump(tester);

      // Then
      final table = tester.getTopLeft(find.byType(DataTable)).dx;
      expect(tester.getTopLeft(find.byType(TextField).first).dx, table);
      expect(
        tester.getTopLeft(find.textContaining('System Admins can')).dx,
        table,
      );
    },
  );
}
