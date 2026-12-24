import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/network/envelope.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_entry.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/waiting_list/presentation/waiting_list_screen.dart';
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

final _ada = WaitingListEntry(
  id: 'e1',
  email: 'ada@example.com',
  joinedAt: DateTime.utc(2026, 11, 1, 9),
  confirmedAt: DateTime.utc(2026, 11, 1, 9, 5),
);

final _grace = WaitingListEntry(
  id: 'e2',
  email: 'grace@example.com',
  joinedAt: DateTime.utc(2026, 11, 2, 9),
  confirmedAt: DateTime.utc(2026, 11, 2, 9, 5),
  invitedAt: DateTime.utc(2026, 12, 3, 10),
);

void main() {
  late _MockWaitingListRepository repository;

  setUp(() {
    repository = _MockWaitingListRepository();
    when(
      () => repository.list(
        page: any(named: 'page'),
        pageSize: any(named: 'pageSize'),
        confirmed: any(named: 'confirmed'),
        invited: any(named: 'invited'),
      ),
    ).thenAnswer(
      (_) async => Success<Page<WaitingListEntry>>(
        Page<WaitingListEntry>(
          items: <WaitingListEntry>[_ada, _grace],
          pageNumber: 1,
          pageSize: 20,
          totalItems: 2,
          totalPages: 1,
        ),
      ),
    );
  });

  Future<void> pump(WidgetTester tester) async {
    await pumpApp(
      tester,
      token: testToken(testJwt(sub: 'id', email: 'a@b.c', role: 1)),
      overrides: [waitingListRepositoryProvider.overrideWithValue(repository)],
      routerFor: (_) => GoRouter(
        initialLocation: '/system-settings/waiting-list',
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (c, s) => const Text('home')),
          GoRoute(
            path: '/system-settings',
            builder: (c, s) => const Text('settings'),
            routes: <RouteBase>[
              GoRoute(
                path: 'waiting-list',
                builder: (c, s) => const WaitingListScreen(),
              ),
              GoRoute(
                path: 'invitations',
                builder: (c, s) => Text(
                  'invitations for ${(s.extra as List<String>?)?.join(', ')}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> select(WidgetTester tester, WaitingListEntry entry) async {
    await tester.tap(find.byKey(WaitingListScreen.selectKey(entry.id)));
    await tester.pump();
  }

  testWidgets('GivenEntries_WhenOpened_ThenEachShowsItsAddressAndDates', (
    tester,
  ) async {
    // When
    await pump(tester);

    // Then
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(find.text('grace@example.com'), findsOneWidget);
    expect(find.text('Joined'), findsWidgets);
    expect(find.text('Confirmed'), findsWidgets);
  });

  testWidgets('GivenTheFilter_WhenUnconfirmedIsChosen_ThenThoseAreRead', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(ChoiceChip, 'Unconfirmed'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.list(page: 1, pageSize: 20, confirmed: false))
        .called(1);
  });

  testWidgets('GivenTwoSelected_WhenRemoveIsConfirmed_ThenEachIsRemoved', (
    tester,
  ) async {
    // Given
    when(() => repository.remove(any()))
        .thenAnswer((_) async => const Success<void>(null));
    await pump(tester);
    await select(tester, _ada);
    await select(tester, _grace);

    // When
    await tester.tap(find.byKey(WaitingListScreen.removeKey));
    await tester.pumpAndSettle();
    expect(find.text('Remove 2 entries?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.remove('e1')).called(1);
    verify(() => repository.remove('e2')).called(1);
    expect(find.text('2 entries removed.'), findsOneWidget);
  });

  testWidgets('GivenASelection_WhenTheDialogIsCancelled_ThenNothingIsRemoved', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await select(tester, _ada);

    // When
    await tester.tap(find.byKey(WaitingListScreen.removeKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.remove(any()));
  });

  testWidgets('GivenARefusedRemoval_WhenRemoved_ThenItShowsByItsAddress', (
    tester,
  ) async {
    // Given
    when(() => repository.remove('e1'))
        .thenAnswer((_) async => const Success<void>(null));
    when(() => repository.remove('e2')).thenAnswer(
      (_) async => const FailureResult<void>(
        Failure(
          kind: FailureKind.server,
          errors: <String>['Something went wrong.'],
        ),
      ),
    );
    await pump(tester);
    await select(tester, _ada);
    await select(tester, _grace);

    // When
    await tester.tap(find.byKey(WaitingListScreen.removeKey));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    // Then
    expect(
      find.text('grace@example.com: Something went wrong.'),
      findsOneWidget,
    );
  });

  testWidgets('GivenNothingSelected_WhenShown_ThenRemoveAndInviteAreOff', (
    tester,
  ) async {
    // When
    await pump(tester);

    // Then
    for (final key in <Key>[
      WaitingListScreen.removeKey,
      WaitingListScreen.inviteKey,
    ]) {
      expect(
        tester.widget<ButtonStyleButton>(find.byKey(key)).onPressed,
        isNull,
      );
    }
  });

  // UI-46: the selected addresses go to Heimdall's send form.
  testWidgets(
    'GivenTwoSelectedEntries_WhenInvitePressed_ThenTheFormOpensWithBothAddresses',
    (tester) async {
      // Given
      await pump(tester);
      await select(tester, _ada);
      await select(tester, _grace);

      // When
      await tester.tap(find.byKey(WaitingListScreen.inviteKey));
      await tester.pumpAndSettle();

      // Then
      expect(
        find.text('invitations for ada@example.com, grace@example.com'),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenAnInvitedEntry_ThenItsInvitedDateIsShown', (tester) async {
    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(WaitingListScreen));
    expect(find.text('Invited'), findsWidgets);
    expect(
      find.text(formatDateTime(context, DateTime.utc(2026, 12, 3, 10))),
      findsOneWidget,
    );
  });

  testWidgets('GivenTheNotInvitedFilter_WhenChosen_ThenOnlyThoseAreAsked', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(FilterChip, 'Not invited yet'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.list(
        page: 1,
        pageSize: 20,
        confirmed: true,
        invited: false,
      ),
    ).called(1);
  });

  testWidgets(
    'GivenEntries_WhenOpenedWide_ThenTheFiltersAndTheTableShareALeftEdge',
    (tester) async {
      // When
      await pump(tester);

      // Then
      expect(
        tester.getTopLeft(find.byType(ChoiceChip).first).dx,
        tester.getTopLeft(find.byType(DataTable)).dx,
      );
    },
  );
}
