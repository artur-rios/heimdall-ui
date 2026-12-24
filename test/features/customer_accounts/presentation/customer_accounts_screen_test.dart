import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/customer_accounts_screen.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

class _MockPersonRepository extends Mock implements PersonRepository {}

final _ada = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  status: CustomerAccountStatus.active,
  plan: 'growth',
  planName: 'Growth',
  maxScopes: 5,
  maxUsers: 10000,
  scopes: 2,
  users: 1200,
  complimentary: true,
  complimentaryUntil: DateTime.utc(2027, 1, 31, 12),
  createdAt: DateTime.utc(2026, 12, 1),
);

final _orphan = CustomerAccount(
  id: 'a2',
  status: CustomerAccountStatus.noPlan,
  scopes: 1,
  users: 40,
  complimentary: false,
  createdAt: DateTime.utc(2026, 11, 1),
);

final _grace = CustomerAccount(
  id: 'a3',
  personId: 'p3',
  name: 'Grace Hopper',
  email: 'grace@example.com',
  status: CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  pendingCheckout: true,
  pendingCheckoutAt: DateTime.utc(2026, 12, 17, 9, 30),
  createdAt: DateTime.utc(2026, 11, 15),
);

envelope.Page<T> _page<T>(List<T> items) => envelope.Page<T>(
  items: items,
  pageNumber: 1,
  pageSize: 20,
  totalItems: items.length,
  totalPages: 1,
);

void main() {
  late _MockCustomerAccountRepository repository;
  late _MockPersonRepository persons;

  setUpAll(() {
    registerFallbackValue(CustomerAccountStatus.active);
    registerFallbackValue(DateTime.utc(2026));
  });

  setUp(() {
    repository = _MockCustomerAccountRepository();
    persons = _MockPersonRepository();
    when(
      () => repository.list(
        page: any(named: 'page'),
        pageSize: any(named: 'pageSize'),
        status: any(named: 'status'),
      ),
    ).thenAnswer(
      (_) async => Success<envelope.Page<CustomerAccount>>(
        _page(<CustomerAccount>[_ada, _orphan, _grace]),
      ),
    );
    when(
      () => persons.listScopeAdmins(
        name: any(named: 'name'),
        email: any(named: 'email'),
        excludeOwnersOfScopeId: any(named: 'excludeOwnersOfScopeId'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer(
      (_) async => Success<envelope.Page<PersonSummary>>(
        _page(<PersonSummary>[
          const PersonSummary(
            id: 'p9',
            name: 'Alan Turing',
            email: 'alan@x.io',
          ),
        ]),
      ),
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = expandedWindow,
    double? textScale,
  }) async {
    await pumpApp(
      tester,
      size: size,
      textScale: textScale,
      token: testToken(testJwt(role: 1)),
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(repository),
        personRepositoryProvider.overrideWithValue(persons),
      ],
      routerFor: (_) => GoRouter(
        initialLocation: '/system-settings/customer-accounts',
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (c, s) => const Text('home')),
          GoRoute(
            path: '/system-settings',
            builder: (c, s) => const Text('settings'),
            routes: <RouteBase>[
              GoRoute(
                path: 'customer-accounts',
                builder: (c, s) => const CustomerAccountsScreen(),
              ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('GivenAccounts_WhenShown_ThenEachRowHasStatusPlanAndUsage', (
    tester,
  ) async {
    // When
    await pump(tester);

    // Then
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('No holder'), findsOneWidget);
    expect(find.text('Active'), findsWidgets);
    expect(find.text('Growth'), findsWidgets);
    final context = tester.element(find.byType(CustomerAccountsScreen));
    expect(
      find.text('Free until ${formatDate(context, _ada.complimentaryUntil!)}'),
      findsOneWidget,
    );
    expect(find.text('2 of 5 scopes'), findsOneWidget);
    expect(find.text('1,200 of 10,000 users'), findsOneWidget);
    expect(find.text('1 scope'), findsOneWidget);
    expect(find.text('40 users'), findsOneWidget);
  });

  testWidgets(
    'GivenAnAccount_WhenGrantingGrowth_ThenGrantIsCalledAndTheRowRefreshes',
    (tester) async {
      // Given
      when(
        () => repository.grant(
          any(),
          plan: any(named: 'plan'),
          until: any(named: 'until'),
        ),
      ).thenAnswer((_) async => Success<CustomerAccount>(_ada));
      await pump(tester);

      // When
      await tester.ensureVisible(
        find.byKey(CustomerAccountsScreen.grantKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CustomerAccountsScreen.grantKey('a3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CustomerAccountsScreen.planFieldKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Growth').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Grant'));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.grant('a3', plan: 'growth')).called(1);
      verify(
        () => repository.list(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          status: any(named: 'status'),
        ),
      ).called(2);
      expect(find.text('Grace Hopper is on Growth, free.'), findsOneWidget);
    },
  );

  testWidgets('GivenAGrant_WhenEnded_ThenEndGrantIsCalled', (tester) async {
    // Given
    when(() => repository.endGrant(any()))
        .thenAnswer((_) async => Success<CustomerAccount>(_grace));
    await pump(tester);

    // When
    await tester.ensureVisible(
      find.byKey(CustomerAccountsScreen.endGrantKey('a1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CustomerAccountsScreen.endGrantKey('a1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'End free plan'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.endGrant('a1')).called(1);
  });

  testWidgets('GivenAHolderlessAccount_ThenItCannotBeGranted', (tester) async {
    // When
    await pump(tester);

    // Then
    expect(
      tester
          .widget<IconButton>(find.byKey(CustomerAccountsScreen.grantKey('a2')))
          .onPressed,
      isNull,
    );
    expect(find.byKey(CustomerAccountsScreen.endGrantKey('a3')), findsNothing);
  });

  testWidgets('GivenAConflict_WhenOpening_ThenTheMessageIsShown', (
    tester,
  ) async {
    // Given
    when(
      () => repository.open(
        personId: any(named: 'personId'),
        plan: any(named: 'plan'),
        until: any(named: 'until'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<CustomerAccount>(
        Failure(
          kind: FailureKind.conflict,
          errors: <String>['This person already has a customer account.'],
        ),
      ),
    );
    await pump(tester);

    // When
    await tester.tap(find.byKey(CustomerAccountsScreen.openKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alan Turing'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Open account'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.open(personId: 'p9')).called(1);
    expect(
      find.text('This person already has a customer account.'),
      findsOneWidget,
    );
  });

  testWidgets('GivenAStatusChip_WhenChosen_ThenOnlyThatStatusIsAsked', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(ChoiceChip, 'Past due'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.list(
        page: 1,
        pageSize: 20,
        status: CustomerAccountStatus.pastDue,
      ),
    ).called(1);
  });

  testWidgets(
    'GivenAPendingCheckout_WhenShown_ThenItsRowSaysSinceWhenAndOffersToForgetIt',
    (tester) async {
      // When
      await pump(tester);

      // Then — only the account with a pending checkout offers it
      final context = tester.element(find.byType(CustomerAccountsScreen));
      expect(
        find.text(
          'Checkout pending since '
          '${formatDate(context, _grace.pendingCheckoutAt!)}',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
        findsOneWidget,
      );
      expect(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a1')),
        findsNothing,
      );
      expect(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a2')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'GivenAPendingCheckoutOfUnknownStart_WhenShown_ThenItIsStillOffered',
    (tester) async {
      // Given
      when(
        () => repository.list(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          status: any(named: 'status'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<CustomerAccount>>(
          _page(<CustomerAccount>[
            CustomerAccount(
              id: 'a4',
              personId: 'p4',
              name: 'Linus',
              status: CustomerAccountStatus.noPlan,
              scopes: 0,
              users: 0,
              complimentary: false,
              pendingCheckout: true,
              createdAt: DateTime.utc(2026, 11, 20),
            ),
          ]),
        ),
      );

      // When
      await pump(tester);

      // Then
      expect(find.text('Checkout pending'), findsOneWidget);
      expect(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a4')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenAPendingCheckout_WhenForgetIsTapped_ThenTheConfirmationSaysToRefundAndCancelInMonetaFirst',
    (tester) async {
      // Given
      await pump(tester);

      // When
      await tester.ensureVisible(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();

      // Then
      expect(
        find.text("Forget Grace Hopper's pending checkout?"),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Refund the payment and cancel its subscription in Moneta first, '
          'or the customer pays twice.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('the customer can check out again'),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenTheConfirmationCanceled_WhenForgetting_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await tester.ensureVisible(
      find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.forgetPendingCheckout(any()));
  });

  testWidgets(
    'GivenAPendingCheckout_WhenForgetIsConfirmed_ThenItIsForgottenAndTheOutcomeShown',
    (tester) async {
      // Given
      when(() => repository.forgetPendingCheckout(any()))
          .thenAnswer((_) async => Success<CustomerAccount>(_grace));
      await pump(tester);

      // When
      await tester.ensureVisible(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Forget pending checkout'),
      );
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.forgetPendingCheckout('a3')).called(1);
      expect(
        find.text(
          "Grace Hopper's pending checkout is forgotten: they can check out "
          'again.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenAnOpenCheckout_WhenForgetIsConfirmed_ThenTheApiMessageIsShown',
    (tester) async {
      // Given
      const message =
          'The checkout is still open. The customer can check out again, '
          'which cancels it.';
      when(() => repository.forgetPendingCheckout(any())).thenAnswer(
        (_) async => const FailureResult<CustomerAccount>(
          Failure(kind: FailureKind.conflict, errors: <String>[message]),
        ),
      );
      await pump(tester);

      // When
      await tester.ensureVisible(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(CustomerAccountsScreen.forgetCheckoutKey('a3')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Forget pending checkout'),
      );
      await tester.pumpAndSettle();

      // Then
      expect(find.text(message), findsOneWidget);
    },
  );

  testWidgets('GivenThreeWindowSizesAndLargeText_ThenNothingOverflows', (
    tester,
  ) async {
    for (final size in <Size>[compactWindow, mediumWindow, expandedWindow]) {
      // When
      await pump(tester, size: size, textScale: 2);

      // Then
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets(
    'GivenAccounts_WhenOpenedWide_ThenTheFiltersAndTheTableShareALeftEdge',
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
