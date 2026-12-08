import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/persons/presentation/person_list_screen.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockPersonRepository extends Mock implements PersonRepository {}

class _MockScopeRepository extends Mock implements ScopeRepository {}

const _ada = Person(
  id: 'person-1',
  name: 'Ada',
  email: 'ada@example.com',
  role: Role.user,
);

envelope.Page<Person> _page({
  List<Person> items = const <Person>[_ada],
  int pageNumber = 1,
  int totalPages = 1,
}) => envelope.Page<Person>(
  items: items,
  pageNumber: pageNumber,
  pageSize: 20,
  totalItems: items.length,
  totalPages: totalPages,
);

ScopeRepository _scopes(Scope scope) {
  final scopes = _MockScopeRepository();
  when(
    () => scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
  ).thenAnswer((_) async => Success<Scope>(scope));

  return scopes;
}

const Size _compact = Size(400, 900);
const Size _medium = Size(800, 900);
const Size _expanded = Size(1400, 900);

void main() {
  late _MockPersonRepository repository;
  late InMemoryTokenStore store;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = _expanded,
    ThemeData? theme,
    int role = 1,
    Scope? scope,
    ScopeRepository? scopeRepository,
  }) async {
    router = GoRouter(
      initialLocation: '/scopes/scope-1/persons',
      routes: <RouteBase>[
        GoRoute(
          path: '/scopes',
          builder: (context, state) => const Scaffold(body: Text('scopes')),
        ),
        GoRoute(
          path: '/scopes/:scopeId',
          builder: (context, state) => const Scaffold(body: Text('scope')),
        ),
        // Nested as the app's own router is (#156).
        GoRoute(
          path: '/scopes/:scopeId/persons',
          builder: (context, state) =>
              PersonListScreen(scopeId: state.pathParameters['scopeId']!),
          routes: <RouteBase>[
            GoRoute(
              path: 'new',
              builder: (context, state) => const Scaffold(body: Text('create')),
            ),
            GoRoute(
              path: ':personId',
              builder: (context, state) => Scaffold(
                body: Text('detail ${state.pathParameters['personId']}'),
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
      token: testToken(testJwt(sub: 'person-9', role: role)),
      overrides: <Override>[
        personRepositoryProvider.overrideWithValue(repository),
        if (scopeRepository != null)
          scopeRepositoryProvider.overrideWithValue(scopeRepository)
        else if (scope != null)
          scopeRepositoryProvider.overrideWithValue(_scopes(scope)),
      ],
    );
  }

  void answerWith(Result<envelope.Page<Person>> result) {
    when(
      () => repository.listScopePersons(
        scopeId: any(named: 'scopeId'),
        name: any(named: 'name'),
        email: any(named: 'email'),
        includeDeleted: any(named: 'includeDeleted'),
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

  testWidgets('GivenAPageOfPersons_WhenOpened_ThenTheyAreListed', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester);

    // Then
    expect(find.text('Ada'), findsOneWidget);
  });

  testWidgets('GivenAPersonRow_WhenRendered_ThenItsRoleIsShown', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester);

    // Then
    expect(find.text('User'), findsOneWidget);
  });

  // FR-UX-04 — a table when the window is wide, cards when it is not.
  testWidgets('GivenAnExpandedWindow_WhenListed_ThenATableIsShown', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester, size: _expanded);

    // Then
    expect(find.byType(DataTable), findsOneWidget);
  });

  testWidgets('GivenAMediumWindow_WhenListed_ThenATableIsShown', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester, size: _medium);

    // Then
    expect(find.byType(DataTable), findsOneWidget);
  });

  testWidgets('GivenACompactWindow_WhenListed_ThenCardsAreShown', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester, size: _compact);

    // Then
    expect(find.byType(DataTable), findsNothing);
    expect(find.byType(Card), findsOneWidget);
  });

  testWidgets('GivenAPerson_WhenTapped_ThenTheirDetailOpens', (tester) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester, size: _compact);

    // When
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('detail person-1'), findsOneWidget);
  });

  // AF-16a — nobody here yet, which offers UI-17.
  testWidgets('GivenNoPersonsAndNoFilter_WhenListed_ThenCreateIsOffered', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page(items: const <Person>[])));

    // When
    await pump(tester);

    // Then
    expect(find.text('No persons yet'), findsOneWidget);
  });

  // AF-16a — no matches, which offers to clear the filter.
  testWidgets('GivenNoMatches_WhenSearched_ThenClearingIsOffered', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page(items: const <Person>[])));
    await pump(tester);

    // When
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by name'),
      'nobody',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('No persons matched'), findsOneWidget);
  });

  testWidgets('GivenBothFilters_WhenSearched_ThenBothAreSent', (tester) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester);

    // When
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by name'),
      'Ada',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Search by email'),
      'ada@example.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.listScopePersons(
        scopeId: 'scope-1',
        name: 'Ada',
        email: 'ada@example.com',
        includeDeleted: false,
        pageNumber: 1,
      ),
    ).called(1);
  });

  // AF-16b — the returned errors, with a retry.
  testWidgets('GivenARefusedListing_WhenOpened_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerWith(
      const FailureResult<envelope.Page<Person>>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['Page size is too large.'],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Page size is too large.'), findsOneWidget);
  });

  testWidgets('GivenATransportFailure_WhenOpened_ThenARetryIsOffered', (
    tester,
  ) async {
    // Given
    answerWith(
      const FailureResult<envelope.Page<Person>>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
  });

  // AF-16c — a scope this admin does not own.
  testWidgets('GivenAForbiddenScope_WhenOpened_ThenTheRolePanelIsShown', (
    tester,
  ) async {
    // Given
    answerWith(
      const FailureResult<envelope.Page<Person>>(
        Failure(kind: FailureKind.forbidden, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Not available for your role'), findsOneWidget);
  });

  testWidgets('GivenIncludeDeleted_WhenToggled_ThenTheFlagIsSent', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester);

    // When
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.listScopePersons(
        scopeId: 'scope-1',
        name: '',
        email: '',
        includeDeleted: true,
        pageNumber: 1,
      ),
    ).called(1);
  });

  testWidgets('GivenTheIncludeDeletedLabel_WhenTapped_ThenTheFlagIsSent', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester);

    // When
    await tester.tap(find.text('Include deleted'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.listScopePersons(
        scopeId: 'scope-1',
        name: '',
        email: '',
        includeDeleted: true,
        pageNumber: 1,
      ),
    ).called(1);
  });

  testWidgets(
    'GivenARenderedListing_WhenChecked_ThenEveryTapTargetIsLabelled',
    (tester) async {
      // Given
      final handle = tester.ensureSemantics();
      answerWith(Success<envelope.Page<Person>>(_page()));
      await pump(tester);

      // Then
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    },
  );

  testWidgets('GivenSeveralPages_WhenNextTapped_ThenTheNextPageIsRead', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page(totalPages: 3)));
    await pump(tester);

    // When
    await tester.tap(
      find.ancestor(
        of: find.byIcon(Icons.chevron_right),
        matching: find.byType(IconButton),
      ),
    );
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.listScopePersons(
        scopeId: 'scope-1',
        name: '',
        email: '',
        includeDeleted: false,
        pageNumber: 2,
      ),
    ).called(1);
  });

  testWidgets('GivenTheCreateControl_WhenTapped_ThenTheFormOpens', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(FloatingActionButton, 'New person'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('create'), findsOneWidget);
  });

  testWidgets('GivenTheDarkTheme_WhenListed_ThenThePersonsAreStillShown', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.text('Ada'), findsOneWidget);
  });

  // #156 — Back from a record returns to the listing, read again in case the
  // record was changed or deleted there.
  testWidgets('GivenAPersonOpened_WhenSystemBackIsPressed_ThenTheListShows', (
    tester,
  ) async {
    // Given
    answerWith(Success<envelope.Page<Person>>(_page()));
    await pump(tester, size: _compact);
    await tester.tap(find.text('Ada'));
    await tester.pumpAndSettle();

    // When
    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(handled, isTrue);
    expect(find.text('detail person-1'), findsNothing);
    expect(find.text('Ada'), findsOneWidget);
    verify(
      () => repository.listScopePersons(
        scopeId: any(named: 'scopeId'),
        name: any(named: 'name'),
        email: any(named: 'email'),
        includeDeleted: any(named: 'includeDeleted'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).called(2);
  });

  const suspended = Scope(
    id: 'scope-1',
    name: 'Acme',
    description: '',
    customerAccountSuspended: true,
  );

  testWidgets(
    'GivenASuspendedScope_WhenPersonsAreListed_ThenTheNoticeShowsAndNewPersonIsHidden',
    (tester) async {
      // Given
      answerWith(Success<envelope.Page<Person>>(_page()));

      // When
      await pump(tester, role: 2, scope: suspended);

      // Then
      expect(
        find.text(
          "This scope's account is suspended. Its apps can't sign anyone in, "
          'and nothing in it can be created or changed.',
        ),
        findsOneWidget,
      );
      expect(find.text('New person'), findsNothing);
      expect(find.text('Ada'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenASuspendedScope_WhenASystemAdminListsPersons_ThenNewPersonStays',
    (tester) async {
      // Given
      answerWith(Success<envelope.Page<Person>>(_page()));

      // When
      await pump(tester, scope: suspended);

      // Then
      expect(find.text('New person'), findsOneWidget);
    },
  );

  // The documented fallback: only a confirmed suspension hides the actions.
  testWidgets(
    'GivenTheSuspensionReadFails_WhenPersonsAreListed_ThenNewPersonIsOffered',
    (tester) async {
      // Given
      answerWith(Success<envelope.Page<Person>>(_page()));
      final failing = _MockScopeRepository();
      when(
        () => failing.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer(
        (_) async => const FailureResult<Scope>(
          Failure(kind: FailureKind.server, errors: <String>[]),
        ),
      );

      // When
      await pump(tester, role: 2, scopeRepository: failing);

      // Then
      expect(find.text('New person'), findsOneWidget);
      expect(find.textContaining('is suspended'), findsNothing);
    },
  );
}
