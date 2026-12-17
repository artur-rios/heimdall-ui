import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_controller.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_screen.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart';
import 'package:heimdall_ui/features/plans/domain/plan_repository.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart'
    show contactEmail;
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

class _MockPlanRepository extends Mock implements PlanRepository {}

const _plans = <Plan>[
  Plan(
    code: 'starter',
    name: 'Starter',
    maxScopes: 1,
    maxUsers: 1000,
    monthly: <Price>[
      Price(amount: 900, currencyCode: 'USD'),
      Price(amount: 4900, currencyCode: 'BRL'),
    ],
    yearly: <Price>[Price(amount: 9000, currencyCode: 'USD')],
  ),
  Plan(
    code: 'growth',
    name: 'Growth',
    maxScopes: 5,
    maxUsers: 10000,
    monthly: <Price>[Price(amount: 2900, currencyCode: 'USD')],
    yearly: <Price>[Price(amount: 29000, currencyCode: 'USD')],
  ),
];

final _subscribed = CustomerAccount(
  id: 'a1',
  status: CustomerAccountStatus.active,
  plan: 'growth',
  planName: 'Growth',
  maxScopes: 5,
  maxUsers: 10000,
  scopes: 2,
  users: 1400,
  complimentary: false,
  subscribed: true,
  billingCycle: 'monthly',
  currentPeriodEndsAt: DateTime.utc(2027, 1, 5, 12),
  createdAt: DateTime.utc(2026, 12, 1),
);

final _growth = CustomerAccount(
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
  users: 1400,
  complimentary: false,
  subscribed: true,
  billingCycle: 'monthly',
  createdAt: DateTime.utc(2026, 12, 1),
);

final _noPlan = CustomerAccount(
  id: 'a1',
  personId: 'p1',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  status: CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

void main() {
  late _MockCustomerAccountRepository repository;
  late _MockPlanRepository planRepository;
  late List<(Uri, LaunchMode, String?)> launches;

  Future<void> pump(
    WidgetTester tester, {
    Size size = expandedWindow,
    double? textScale,
    bool checkoutCompleted = false,
  }) async {
    final router = GoRouter(
      initialLocation: '/billing',
      routes: <RouteBase>[
        GoRoute(
          path: '/billing',
          builder: (context, state) =>
              BillingScreen(checkoutCompleted: checkoutCompleted),
        ),
        GoRoute(
          path: '/elsewhere',
          builder: (context, state) => const Scaffold(body: Text('elsewhere')),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      size: size,
      textScale: textScale,
      store: InMemoryTokenStore(),
      token: testToken(
        testJwt(role: 2, extra: <String, Object?>{'customerAccount': 'true'}),
      ),
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(repository),
        planRepositoryProvider.overrideWithValue(planRepository),
        billingIsWebProvider.overrideWithValue(true),
        billingLauncherProvider.overrideWithValue((
          url, {
          required mode,
          webOnlyWindowName,
        }) async {
          launches.add((url, mode, webOnlyWindowName));
          return true;
        }),
      ],
    );
  }

  void answerMineWith(Result<CustomerAccount> result) {
    when(() => repository.mine()).thenAnswer((_) async => result);
  }

  setUp(() {
    repository = _MockCustomerAccountRepository();
    planRepository = _MockPlanRepository();
    launches = <(Uri, LaunchMode, String?)>[];
    when(() => planRepository.list())
        .thenAnswer((_) async => const Success<List<Plan>>(_plans));
  });

  testWidgets('GivenAnActiveGrowthAccount_WhenShown_ThenPlanAndUsage', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_growth));

    // When
    await pump(tester);

    // Then
    expect(find.text('Growth'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('2 of 5 scopes'), findsOneWidget);
    expect(find.text('1,400 of 10,000 users'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(find.textContaining('Free'), findsNothing);
  });

  testWidgets('GivenAFreePlanWithAnEnd_WhenShown_ThenItSaysUntilWhen', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'growth',
          planName: 'Growth',
          maxScopes: 5,
          maxUsers: 10000,
          scopes: 2,
          users: 1400,
          complimentary: true,
          complimentaryUntil: DateTime.utc(2027, 1, 31, 12),
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(BillingScreen));
    final date = formatDate(context, DateTime.utc(2027, 1, 31, 12));
    expect(find.text('Free until $date'), findsOneWidget);
  });

  testWidgets('GivenAFreePlanWithNoEnd_WhenShown_ThenItSaysFree', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'scale',
          planName: 'Scale',
          maxScopes: 20,
          maxUsers: 50000,
          scopes: 0,
          users: 0,
          complimentary: true,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('GivenANoPlanAccount_WhenShown_ThenItSaysThereIsNoPlan', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));

    // When
    await pump(tester);

    // Then
    expect(find.text('No plan'), findsOneWidget);
    expect(
      find.text(
        "Your account has no active plan. You can't create scopes or add "
        'users until it has one.',
      ),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('GivenAFailure_WhenShown_ThenItSaysSoAndRetries', (tester) async {
    // Given
    answerMineWith(
      const FailureResult<CustomerAccount>(
        Failure(
          kind: FailureKind.notFound,
          errors: <String>["You don't have a customer account."],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text("You don't have a customer account."), findsOneWidget);
    // The billing banner of the shell reads the account as well.
    verify(() => repository.mine()).called(2);
  });

  testWidgets('GivenNoPlan_WhenShown_ThenThePickerOffersSubscribe', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));

    // When
    await pump(tester);

    // Then
    expect(find.text('Subscribe'), findsNWidgets(2));
    expect(find.text(r'R$ 49,00 / US$ 9.00 per month'), findsOneWidget);
    expect(find.text(r'US$ 29.00 per month'), findsOneWidget);
    expect(
      find.text('You pay in BRL or USD, depending on your billing country.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Yearly'));
    await tester.pump();
    expect(find.text(r'US$ 90.00 per year'), findsOneWidget);
  });

  testWidgets(
    'GivenSubscribe_WhenTapped_ThenTheCheckoutUrlIsLaunchedInPlaceOnWeb',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));
      when(() => repository.checkout('growth', 'monthly')).thenAnswer(
        (_) async => Success<Uri>(Uri.parse('https://pay.example/c/1')),
      );
      await pump(tester);

      // When
      await tester.tap(find.text('Subscribe').last);
      await tester.pumpAndSettle();

      // Then
      expect(launches.single.$1, Uri.parse('https://pay.example/c/1'));
      expect(launches.single.$3, '_self');
    },
  );

  testWidgets(
    'GivenSubscribed_WhenShown_ThenChangePlanAndManagePaymentAreOffered',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_subscribed));

      // When
      await pump(tester);

      // Then
      final context = tester.element(find.byType(BillingScreen));
      final date = formatDate(context, DateTime.utc(2027, 1, 5, 12));
      expect(find.text('Growth plan, billed monthly'), findsOneWidget);
      expect(find.text('Renews on $date'), findsOneWidget);
      expect(find.text('Change plan'), findsOneWidget);
      expect(find.text('Manage payment'), findsOneWidget);
      expect(find.text('Subscribe'), findsNothing);
    },
  );

  testWidgets(
    'GivenChangePlanConfirmed_WhenAccepted_ThenTheApiIsCalledAndTheMessageShown',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_subscribed));
      when(() => repository.changePlan('starter', 'monthly')).thenAnswer(
        (_) async => const Success<String?>('Your plan change was sent.'),
      );
      await pump(tester);
      await tester.tap(find.text('Change plan'));
      await tester.pumpAndSettle();
      expect(find.text('Current plan'), findsOneWidget);

      // When
      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'A change that costs more is charged now and shows once the '
          'payment is confirmed; one that costs less starts at your next '
          'renewal.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.changePlan('starter', 'monthly')).called(1);
      expect(find.text('Your plan change was sent.'), findsOneWidget);
      verify(() => repository.mine()).called(5);
    },
  );

  testWidgets(
    'GivenTheCurrentPlanChosen_WhenConfirmed_ThenItIsKeptAndTheApiIsCalled',
    (tester) async {
      // Given — a cheaper plan may be waiting for the renewal: choosing the
      // current one again is how it is taken back
      answerMineWith(Success<CustomerAccount>(_subscribed));
      when(() => repository.changePlan('growth', 'monthly')).thenAnswer(
        (_) async => const Success<String?>('Your plan stays as it is.'),
      );
      await pump(tester);
      await tester.tap(find.text('Change plan'));
      await tester.pumpAndSettle();

      // When — Growth, monthly, is the account's own
      await tester.tap(find.text('Choose').at(1));
      await tester.pumpAndSettle();
      expect(find.text('Keep your current plan?'), findsOneWidget);
      expect(
        find.text(
          'A change waiting for your next renewal, if any, is canceled.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.changePlan('growth', 'monthly')).called(1);
      expect(find.text('Your plan stays as it is.'), findsOneWidget);
    },
  );

  testWidgets('GivenACancelAtPeriodEnd_WhenShown_ThenItSaysEndsOnNotRenewsOn', (
    tester,
  ) async {
    // Given — canceled in Moneta's customer area: active until the period ends
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'growth',
          planName: 'Growth',
          maxScopes: 5,
          maxUsers: 10000,
          scopes: 2,
          users: 1400,
          complimentary: false,
          subscribed: true,
          billingCycle: 'monthly',
          currentPeriodEndsAt: DateTime.utc(2027, 1, 5, 12),
          cancelsAtPeriodEnd: true,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(BillingScreen));
    final date = formatDate(context, DateTime.utc(2027, 1, 5, 12));
    expect(find.text('Ends on $date'), findsOneWidget);
    expect(find.textContaining('Renews on'), findsNothing);
  });

  testWidgets(
    'GivenPastDueByFailedPaymentWithNoGraceEnd_WhenShown_ThenNoDateAndManagePaymentFirst',
    (tester) async {
      // Given — Moneta retries a failed renewal: no grace period runs
      answerMineWith(
        Success<CustomerAccount>(
          CustomerAccount(
            id: 'a1',
            status: CustomerAccountStatus.pastDue,
            plan: 'growth',
            planName: 'Growth',
            maxScopes: 5,
            maxUsers: 10000,
            scopes: 2,
            users: 1,
            complimentary: false,
            subscribed: true,
            billingCycle: 'monthly',
            currentPeriodEndsAt: DateTime.utc(2027, 1, 5, 12),
            lapseCause: LapseCause.paymentFailed,
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      );

      // When
      await pump(tester);

      // Then
      expect(find.text('Payment overdue'), findsOneWidget);
      expect(find.textContaining('Update your payment by'), findsNothing);
      final manage = tester.getTopLeft(find.text('Manage payment'));
      final change = tester.getTopLeft(find.text('Change plan'));
      // First in reading order: a row above, or before it on the same row.
      expect(
        manage.dy < change.dy ||
            (manage.dy == change.dy && manage.dx < change.dx),
        isTrue,
      );
    },
  );

  testWidgets('GivenPastDue_WhenShown_ThenTheGraceDateIsShown', (tester) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.pastDue,
          plan: 'growth',
          planName: 'Growth',
          maxScopes: 5,
          maxUsers: 10000,
          scopes: 2,
          users: 1,
          complimentary: false,
          subscribed: true,
          billingCycle: 'yearly',
          graceEndsAt: DateTime.utc(2027, 1, 19, 12),
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(BillingScreen));
    final date = formatDate(context, DateTime.utc(2027, 1, 19, 12));
    expect(find.text('Payment overdue'), findsOneWidget);
    expect(find.text('Update your payment by $date'), findsOneWidget);
    expect(find.text('Manage payment'), findsOneWidget);
  });

  testWidgets(
    'GivenASuspendedAccount_WhenBillingOpens_ThenTheDeletionDateAndPlansShow',
    (tester) async {
      // Given
      answerMineWith(
        Success<CustomerAccount>(
          CustomerAccount(
            id: 'a1',
            status: CustomerAccountStatus.suspended,
            scopes: 2,
            users: 0,
            complimentary: false,
            suspendedAt: DateTime.utc(2027, 1, 20, 12),
            deletionDueAt: DateTime.utc(2027, 2, 19, 12),
            lapseCause: LapseCause.paymentFailed,
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      );

      // When
      await pump(tester);

      // Then
      final context = tester.element(find.byType(BillingScreen));
      final since = formatDate(context, DateTime.utc(2027, 1, 20, 12));
      final due = formatDate(context, DateTime.utc(2027, 2, 19, 12));
      expect(
        find.text(
          'Suspended since $since. Your scopes will be deleted on $due.',
        ),
        findsOneWidget,
      );
      expect(find.text('Subscribe'), findsNWidgets(2));
      expect(find.text('Manage payment'), findsNothing);
    },
  );

  testWidgets(
    'GivenASuspendedAccountWithNoDeletionDate_WhenBillingOpens_ThenOnlySince',
    (tester) async {
      // Given
      answerMineWith(
        Success<CustomerAccount>(
          CustomerAccount(
            id: 'a1',
            status: CustomerAccountStatus.suspended,
            scopes: 2,
            users: 0,
            complimentary: false,
            suspendedAt: DateTime.utc(2027, 1, 20, 12),
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      );

      // When
      await pump(tester);

      // Then
      final context = tester.element(find.byType(BillingScreen));
      final since = formatDate(context, DateTime.utc(2027, 1, 20, 12));
      expect(find.text('Suspended since $since.'), findsOneWidget);
      expect(find.textContaining('will be deleted'), findsNothing);
      expect(find.text('Subscribe'), findsNWidgets(2));
    },
  );

  testWidgets('GivenPastDueByEndedGrant_WhenShown_ThenTheCauseWordingShows', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.pastDue,
          scopes: 2,
          users: 1,
          complimentary: false,
          graceEndsAt: DateTime.utc(2027, 1, 19, 12),
          lapseCause: LapseCause.grantEnded,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    final context = tester.element(find.byType(BillingScreen));
    final date = formatDate(context, DateTime.utc(2027, 1, 19, 12));
    expect(find.text('Free plan ended'), findsOneWidget);
    expect(find.text('Choose a plan by $date'), findsOneWidget);
    expect(find.text('Payment overdue'), findsNothing);
  });

  testWidgets('GivenAFreeGrantLapsedUnrecorded_WhenShown_ThenTheHeadingShows', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.pastDue,
          scopes: 2,
          users: 1,
          complimentary: true,
          complimentaryUntil: DateTime.utc(2026, 12, 1, 12),
          createdAt: DateTime.utc(2026, 11, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Free plan ended'), findsOneWidget);
    expect(find.text('Payment overdue'), findsNothing);
    expect(find.textContaining('Choose a plan by'), findsNothing);
  });

  testWidgets(
    'GivenASuspendedAccountHoldingItsSubscription_WhenBillingOpens_ThenPayTheOpenBill',
    (tester) async {
      // Given
      answerMineWith(
        Success<CustomerAccount>(
          CustomerAccount(
            id: 'a1',
            status: CustomerAccountStatus.suspended,
            plan: 'growth',
            planName: 'Growth',
            maxScopes: 5,
            maxUsers: 10000,
            scopes: 2,
            users: 0,
            complimentary: false,
            subscribed: true,
            billingCycle: 'monthly',
            suspendedAt: DateTime.utc(2027, 1, 20, 12),
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      );

      // When
      await pump(tester);

      // Then — Moneta suspended it for an unpaid bill and keeps the
      // subscription: paying the bill in its customer area restores it, and
      // the API refuses a new checkout
      final context = tester.element(find.byType(BillingScreen));
      final since = formatDate(context, DateTime.utc(2027, 1, 20, 12));
      expect(
        find.text(
          'Suspended since $since. Pay the open bill to restore your account, '
          'or write to $contactEmail for help.',
        ),
        findsOneWidget,
      );
      expect(find.text('Manage payment'), findsOneWidget);
      expect(find.text('Subscribe'), findsNothing);
      expect(find.text('Change plan'), findsNothing);
    },
  );

  testWidgets('GivenComplimentaryWithNoEnd_WhenShown_ThenNoPicker', (
    tester,
  ) async {
    // Given
    answerMineWith(
      Success<CustomerAccount>(
        CustomerAccount(
          id: 'a1',
          status: CustomerAccountStatus.active,
          plan: 'scale',
          planName: 'Scale',
          maxScopes: 20,
          maxUsers: 50000,
          scopes: 0,
          users: 0,
          complimentary: true,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Your free plan has no end date.'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
  });

  // Review Focus 5: billing off, the API lists the plans without prices.
  testWidgets(
    'GivenPlansWithoutPrices_WhenPickerShown_ThenLimitsAndNoPricesAndNoSubscribeButton',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));
      when(() => planRepository.list()).thenAnswer(
        (_) async => const Success<List<Plan>>(<Plan>[
          Plan(code: 'starter', name: 'Starter', maxScopes: 1, maxUsers: 1000),
        ]),
      );

      // When
      await pump(tester);

      // Then
      expect(find.text('1 scopes, 1,000 users'), findsOneWidget);
      expect(find.text('Price shown at checkout'), findsNothing);
      expect(find.textContaining('per month'), findsNothing);
      expect(find.textContaining('You pay in'), findsNothing);
      expect(find.text('Subscribe'), findsNothing);
      // AF-48j: the customer is told why, and whom to ask
      expect(
        find.text(
          "Plans can't be bought here right now. Write to $contactEmail "
          'for help.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenPlansWithPrices_WhenPickerShown_ThenNoCantBeBoughtLine', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));

    // When
    await pump(tester);

    // Then
    expect(find.textContaining("can't be bought"), findsNothing);
  });

  // AF-48e: the plans could not be read, so the page's own stand in.
  testWidgets(
    'GivenThePlansCallFails_WhenShown_ThenThePagesPlansWithPriceShownAtCheckout',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));
      when(() => planRepository.list()).thenAnswer(
        (_) async => const FailureResult<List<Plan>>(
          Failure(kind: FailureKind.network, errors: <String>['offline']),
        ),
      );

      // When
      await pump(tester);

      // Then
      expect(find.text('Price shown at checkout'), findsNWidgets(3));
      expect(find.text('Subscribe'), findsNWidgets(3));
    },
  );

  testWidgets('GivenA503_WhenSubscribing_ThenTheMessageIsShown', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));
    when(() => repository.checkout(any(), any())).thenAnswer(
      (_) async => const FailureResult<Uri>(
        Failure(
          kind: FailureKind.server,
          errors: <String>[
            "Billing isn't available right now. Try again later.",
          ],
        ),
      ),
    );
    await pump(tester);

    // When
    await tester.tap(find.text('Subscribe').first);
    await tester.pumpAndSettle();

    // Then
    expect(
      find.text("Billing isn't available right now. Try again later."),
      findsOneWidget,
    );
  });

  testWidgets(
    'GivenCheckoutCompleted_WhenNotYetSubscribed_ThenItSaysPaymentReceived',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));

      // When
      await pump(tester, checkoutCompleted: true);

      // Then
      expect(
        find.text(
          'Payment received. Your plan shows here once the payment provider '
          'confirms it.',
        ),
        findsOneWidget,
      );
      // The poll's timer is cancelled with the screen.
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('GivenThePoll_WhenBillingIsLeft_ThenNoFurtherReadsAreMade', (
    tester,
  ) async {
    // Given
    answerMineWith(Success<CustomerAccount>(_noPlan));
    await pump(tester, checkoutCompleted: true);
    GoRouter.of(tester.element(find.byType(BillingScreen))).go('/elsewhere');
    await tester.pumpAndSettle();
    clearInteractions(repository);

    // When
    await tester.pump(const Duration(seconds: 10));

    // Then
    verifyNever(() => repository.mine());
  });

  testWidgets(
    'GivenCheckoutCompleted_WhenNotYetSubscribed_ThenSubscribeIsDisabled',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));

      // When
      await pump(tester, checkoutCompleted: true);

      // Then
      final buttons = tester.widgetList<FilledButton>(
        find.widgetWithText(FilledButton, 'Subscribe'),
      );
      expect(buttons, isNotEmpty);
      expect(buttons.every((button) => button.onPressed == null), isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'GivenThePollsRunOut_WhenStillNotSubscribed_ThenItHintsAtReloadingAndKeepsSubscribeDisabled',
    (tester) async {
      // Given
      answerMineWith(Success<CustomerAccount>(_noPlan));
      await pump(tester, checkoutCompleted: true);
      const hint =
          'Still waiting for the payment provider. Reload this page in a '
          'few minutes.';
      expect(find.text(hint), findsNothing);

      // When
      for (var i = 0; i < 11; i++) {
        await tester.pump(const Duration(seconds: 3));
      }

      // Then
      expect(find.text(hint), findsOneWidget);
      final buttons = tester.widgetList<FilledButton>(
        find.widgetWithText(FilledButton, 'Subscribe'),
      );
      expect(buttons.every((button) => button.onPressed == null), isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final (name, size) in <(String, Size)>[
    ('Compact', compactWindow),
    ('Medium', mediumWindow),
    ('Expanded', expandedWindow),
  ]) {
    testWidgets(
      'GivenThreeWindowSizesAndLargeText_WhenShown_ThenNothingOverflows: $name',
      (tester) async {
        // Given
        answerMineWith(Success<CustomerAccount>(_growth));

        // When
        await pump(tester, size: size, textScale: 2);

        // Then
        expect(find.text('Growth'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
