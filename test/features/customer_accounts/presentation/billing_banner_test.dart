import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_banner.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart'
    show contactEmail;
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

final DateTime _grace = DateTime.utc(2027, 1, 19, 12);
final DateTime _suspendedAt = DateTime.utc(2027, 1, 20, 12);
final DateTime _deletion = DateTime.utc(2027, 2, 19, 12);

CustomerAccount _account({
  CustomerAccountStatus status = CustomerAccountStatus.active,
  DateTime? graceEndsAt,
  DateTime? suspendedAt,
  DateTime? deletionDueAt,
  LapseCause? lapseCause,
  bool complimentary = false,
  bool atUserLimit = false,
  bool overScopeLimit = false,
  bool subscribed = false,
}) => CustomerAccount(
  id: 'a1',
  status: status,
  maxScopes: 5,
  maxUsers: 100,
  scopes: overScopeLimit ? 6 : 2,
  users: atUserLimit ? 100 : 1,
  complimentary: complimentary,
  createdAt: DateTime.utc(2026, 12, 1),
  graceEndsAt: graceEndsAt,
  suspendedAt: suspendedAt,
  deletionDueAt: deletionDueAt,
  lapseCause: lapseCause,
  subscribed: subscribed,
);

void main() {
  late _MockCustomerAccountRepository repository;

  Future<void> pump(
    WidgetTester tester, {
    bool customer = true,
    String initialLocation = '/',
  }) async {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: BillingBanner()),
        ),
        GoRoute(
          path: '/billing',
          builder: (context, state) => const Scaffold(
            body: Column(
              children: <Widget>[BillingBanner(), Text('Billing page')],
            ),
          ),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      store: InMemoryTokenStore(),
      token: testToken(
        testJwt(
          role: 2,
          extra: <String, Object?>{if (customer) 'customerAccount': 'true'},
        ),
      ),
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(repository),
      ],
    );
  }

  Future<void> pumpAccount(
    WidgetTester tester,
    CustomerAccount account, {
    String initialLocation = '/',
  }) async {
    when(() => repository.mine())
        .thenAnswer((_) async => Success<CustomerAccount>(account));
    await pump(tester, initialLocation: initialLocation);
  }

  String date(WidgetTester tester, DateTime value) =>
      formatDate(tester.element(find.byType(Scaffold)), value);

  setUp(() {
    repository = _MockCustomerAccountRepository();
  });

  testWidgets(
    'GivenSuspendedInAWideWindow_WhenShown_ThenItsIconStartsAtThePageInset',
    (tester) async {
      // Given / When
      await pumpAccount(
        tester,
        _account(status: CustomerAccountStatus.suspended),
      );

      // Then
      // The band spans the panel; what it says starts under the title.
      expect(
        tester.getTopLeft(find.byIcon(Icons.warning_amber_outlined)).dx,
        BifrostSizes.pageInsetExpanded,
      );
    },
  );

  testWidgets('GivenSuspended_WhenShown_ThenItSaysWhenScopesAreDeleted', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(
        status: CustomerAccountStatus.suspended,
        suspendedAt: _suspendedAt,
        deletionDueAt: _deletion,
      ),
    );

    expect(
      find.text(
        "Your account is suspended: your apps can't sign anyone in. Your "
        'scopes will be deleted on ${date(tester, _deletion)}; choose a plan '
        'before then to restore everything.',
      ),
      findsOneWidget,
    );
    expect(find.text('Open Billing'), findsOneWidget);
  });

  testWidgets('GivenSuspendedWithNoDeletionDate_WhenShown_ThenNoDateIsGiven', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(status: CustomerAccountStatus.suspended),
    );

    expect(
      find.text(
        "Your account is suspended: your apps can't sign anyone in. Choose a "
        'plan to restore everything.',
      ),
      findsOneWidget,
    );
  });

  // AF-48i: Moneta suspended it for an unpaid bill and keeps the
  // subscription, so paying the bill is what restores it.
  testWidgets(
    'GivenSuspendedHoldingItsSubscription_WhenShown_ThenItAsksToPayTheOpenBill',
    (tester) async {
      await pumpAccount(
        tester,
        _account(
          status: CustomerAccountStatus.suspended,
          suspendedAt: _suspendedAt,
          subscribed: true,
        ),
      );

      expect(
        find.text(
          "Your account is suspended: your apps can't sign anyone in. Pay "
          'the open bill to restore everything, or write to $contactEmail.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenPastDueByPayment_WhenShown_ThenItAsksToUpdatePayment', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(
        status: CustomerAccountStatus.pastDue,
        graceEndsAt: _grace,
        lapseCause: LapseCause.paymentFailed,
      ),
    );

    expect(
      find.text(
        "Your payment didn't go through. Update it by ${date(tester, _grace)} "
        'to keep your scopes working.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenPastDueByEndedSubscription_WhenShown_ThenItSaysSo', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(
        status: CustomerAccountStatus.pastDue,
        graceEndsAt: _grace,
        lapseCause: LapseCause.subscriptionEnded,
      ),
    );

    expect(
      find.text(
        'Your subscription has ended. Choose a plan by ${date(tester, _grace)} '
        'to keep your scopes working.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenPastDueByEndedGrant_WhenShown_ThenItSaysTheFreePlanEnded', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(
        status: CustomerAccountStatus.pastDue,
        graceEndsAt: _grace,
        lapseCause: LapseCause.grantEnded,
      ),
    );

    expect(
      find.text(
        'Your free plan has ended. Choose a plan by ${date(tester, _grace)} '
        'to keep your scopes working.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenPastDueWithNoCause_WhenShown_ThenItUsesThePaymentWording', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(status: CustomerAccountStatus.pastDue, graceEndsAt: _grace),
    );

    expect(
      find.text(
        "Your payment didn't go through. Update it by ${date(tester, _grace)} "
        'to keep your scopes working.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenPastDueWithNoGraceEnd_WhenShown_ThenTheDateClauseIsLeft', (
    tester,
  ) async {
    for (final (cause, text) in <(LapseCause?, String)>[
      (
        LapseCause.paymentFailed,
        "Your payment didn't go through. Update it to keep your scopes "
            'working.',
      ),
      (
        LapseCause.subscriptionEnded,
        'Your subscription has ended. Choose a plan to keep your scopes '
            'working.',
      ),
      (
        LapseCause.grantEnded,
        'Your free plan has ended. Choose a plan to keep your scopes working.',
      ),
    ]) {
      await pumpAccount(
        tester,
        _account(status: CustomerAccountStatus.pastDue, lapseCause: cause),
      );

      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('GivenActiveOverScopeLimit_WhenShown_ThenItSaysSo', (
    tester,
  ) async {
    await pumpAccount(tester, _account(overScopeLimit: true));

    expect(
      find.text(
        'Your account has more scopes than its plan allows. Choose a larger '
        'plan or delete a scope.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenActiveAtUserLimit_WhenShown_ThenItSaysThePlanIsFull', (
    tester,
  ) async {
    await pumpAccount(tester, _account(atUserLimit: true));

    expect(
      find.text(
        'Your plan is full: your apps take no new users. Choose a larger '
        'plan.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenOverScopeAndUserLimit_WhenShown_ThenOnlyTheScopeMessage', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(overScopeLimit: true, atUserLimit: true),
    );

    expect(find.textContaining('more scopes than'), findsOneWidget);
    expect(find.textContaining('plan is full'), findsNothing);
  });

  testWidgets('GivenActiveWithinLimits_WhenShown_ThenNoBanner', (tester) async {
    await pumpAccount(tester, _account());

    expect(find.text('Open Billing'), findsNothing);
  });

  testWidgets('GivenSuspendedAndOverALimit_WhenShown_ThenOnlySuspended', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(
        status: CustomerAccountStatus.suspended,
        deletionDueAt: _deletion,
        atUserLimit: true,
        overScopeLimit: true,
      ),
    );

    expect(find.textContaining('is suspended'), findsOneWidget);
    expect(find.textContaining('more scopes than'), findsNothing);
    expect(find.textContaining('plan is full'), findsNothing);
  });

  testWidgets('GivenTheAccountFailsToLoad_WhenShown_ThenNoBanner', (
    tester,
  ) async {
    when(() => repository.mine()).thenAnswer(
      (_) async => const FailureResult<CustomerAccount>(
        Failure(kind: FailureKind.server, errors: <String>['boom']),
      ),
    );

    await pump(tester);

    expect(find.text('Open Billing'), findsNothing);
  });

  testWidgets('GivenTheAccountIsLoading_WhenShown_ThenNoBanner', (
    tester,
  ) async {
    when(() => repository.mine()).thenAnswer(
      (_) => Future<Result<CustomerAccount>>.delayed(
        const Duration(seconds: 1),
        () => Success<CustomerAccount>(_account(overScopeLimit: true)),
      ),
    );

    await pump(tester);

    expect(find.text('Open Billing'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('GivenASessionWithoutAnAccount_WhenShown_ThenNoBannerAndNoCall', (
    tester,
  ) async {
    await pump(tester, customer: false);

    expect(find.text('Open Billing'), findsNothing);
    verifyNever(() => repository.mine());
  });

  testWidgets('GivenTheBanner_WhenOpenBillingIsTapped_ThenBillingOpens', (
    tester,
  ) async {
    await pumpAccount(tester, _account(overScopeLimit: true));

    await tester.tap(find.text('Open Billing'));
    await tester.pumpAndSettle();

    expect(find.text('Billing page'), findsOneWidget);
  });

  testWidgets(
    'GivenAFreeGrantThatLapsedUnrecorded_WhenShown_ThenItSaysTheFreePlanEnded',
    (tester) async {
      await pumpAccount(
        tester,
        _account(status: CustomerAccountStatus.pastDue, complimentary: true),
      );

      expect(
        find.text(
          'Your free plan has ended. Choose a plan to keep your scopes '
          'working.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenTheBanner_WhenShown_ThenItIsALiveRegion', (tester) async {
    // Given
    // When
    await pumpAccount(
      tester,
      _account(status: CustomerAccountStatus.suspended),
    );

    // Then
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(BillingBanner),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.liveRegion, isTrue);
    expect(semantics.container, isTrue);
  });

  testWidgets('GivenTheBillingScreen_WhenTheBannerShows_ThenNoOpenButton', (
    tester,
  ) async {
    await pumpAccount(
      tester,
      _account(overScopeLimit: true),
      initialLocation: '/billing',
    );

    expect(find.textContaining('more scopes than'), findsOneWidget);
    expect(find.text('Open Billing'), findsNothing);
  });
}
