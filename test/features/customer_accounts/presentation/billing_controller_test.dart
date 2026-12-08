import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_controller.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/my_customer_account.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart';
import 'package:heimdall_ui/features/plans/domain/plan_repository.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_changes.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_detail_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../support/pump_app.dart';

class _MockAccounts extends Mock implements CustomerAccountRepository {}

class _MockPlans extends Mock implements PlanRepository {}

class _MockScopes extends Mock implements ScopeRepository {}

CustomerAccount _account({bool subscribed = false}) => CustomerAccount(
  id: 'a1',
  status: subscribed
      ? CustomerAccountStatus.active
      : CustomerAccountStatus.noPlan,
  scopes: 0,
  users: 0,
  complimentary: false,
  subscribed: subscribed,
  createdAt: DateTime.utc(2026, 12, 1),
);

class _Launch {
  _Launch(this.url, this.mode, this.windowName);

  final Uri url;
  final LaunchMode mode;
  final String? windowName;
}

void main() {
  late _MockAccounts accounts;
  late _MockPlans plans;
  late List<_Launch> launches;

  ProviderContainer build({bool web = true}) {
    return testContainer(
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(accounts),
        planRepositoryProvider.overrideWithValue(plans),
        billingIsWebProvider.overrideWithValue(web),
        billingLauncherProvider.overrideWithValue((
          url, {
          required mode,
          webOnlyWindowName,
        }) async {
          launches.add(_Launch(url, mode, webOnlyWindowName));
          return true;
        }),
      ],
    );
  }

  setUp(() {
    accounts = _MockAccounts();
    plans = _MockPlans();
    launches = <_Launch>[];
    when(() => plans.list())
        .thenAnswer((_) async => const Success<List<Plan>>(<Plan>[]));
    when(() => accounts.mine())
        .thenAnswer((_) async => Success<CustomerAccount>(_account()));
  });

  test(
    'GivenSubscribe_WhenOnWeb_ThenTheCheckoutUrlIsLaunchedInPlace',
    () async {
      // Given
      when(() => accounts.checkout('growth', 'yearly')).thenAnswer(
        (_) async => Success<Uri>(Uri.parse('https://pay.example/c/1')),
      );
      final container = build();
      final controller = container.read(billingControllerProvider.notifier);
      await controller.load();

      // When
      await controller.subscribe('growth', 'yearly');

      // Then
      expect(launches.single.url, Uri.parse('https://pay.example/c/1'));
      expect(launches.single.windowName, '_self');
    },
  );

  test('GivenSubscribe_WhenNotOnWeb_ThenItOpensExternally', () async {
    // Given
    when(
      () => accounts.checkout('growth', 'monthly'),
    ).thenAnswer((_) async => Success<Uri>(Uri.parse('https://pay.example/c')));
    final container = build(web: false);
    final controller = container.read(billingControllerProvider.notifier);
    await controller.load();

    // When
    await controller.subscribe('growth', 'monthly');

    // Then
    expect(launches.single.mode, LaunchMode.externalApplication);
    expect(launches.single.windowName, isNull);
  });

  test('GivenManagePayment_WhenOnWeb_ThenThePortalOpensInPlace', () async {
    // Given
    when(
      () => accounts.portal(),
    ).thenAnswer((_) async => Success<Uri>(Uri.parse('https://pay.example/p')));
    final container = build();
    final controller = container.read(billingControllerProvider.notifier);
    await controller.load();

    // When
    await controller.managePayment();

    // Then
    expect(launches.single.windowName, '_self');
  });

  test('GivenA503_WhenSubscribing_ThenTheApisMessageIsKept', () async {
    // Given
    when(() => accounts.checkout('growth', 'monthly')).thenAnswer(
      (_) async => const FailureResult<Uri>(
        Failure(
          kind: FailureKind.server,
          errors: <String>[
            "Billing isn't available right now. Try again later.",
          ],
        ),
      ),
    );
    final container = build();
    final controller = container.read(billingControllerProvider.notifier);
    await controller.load();

    // When
    await controller.subscribe('growth', 'monthly');

    // Then
    final state = container.read(billingControllerProvider) as BillingLoaded;
    expect(state.error, "Billing isn't available right now. Try again later.");
    expect(launches, isEmpty);
  });

  test(
    'GivenChangePlan_WhenAccepted_ThenTheMessageIsKeptAndTheAccountReloaded',
    () async {
      // Given
      when(() => accounts.changePlan('scale', 'monthly')).thenAnswer(
        (_) async => const Success<String?>('Your plan change was sent.'),
      );
      final container = build();
      final controller = container.read(billingControllerProvider.notifier);
      await controller.load();

      // When
      await controller.changePlan('scale', 'monthly');

      // Then
      final state = container.read(billingControllerProvider) as BillingLoaded;
      expect(state.notice, 'Your plan change was sent.');
      verify(() => accounts.mine()).called(2);
    },
  );

  test(
    'GivenCheckoutCompleted_WhenTheAccountBecomesSubscribed_ThenPollingStops',
    () {
      fakeAsync((async) {
        // Given
        var reads = 0;
        when(() => accounts.mine()).thenAnswer((_) async {
          reads++;
          return Success<CustomerAccount>(_account(subscribed: reads >= 3));
        });
        final container = build();
        final controller = container.read(billingControllerProvider.notifier);

        // When
        unawaited(controller.load(checkoutCompleted: true));
        async.elapse(const Duration(seconds: 3));
        async.elapse(const Duration(seconds: 3));
        async.elapse(const Duration(seconds: 30));

        // Then
        expect(reads, 3);
        final state = container.read(billingControllerProvider);
        expect((state as BillingLoaded).account.subscribed, isTrue);
        expect(state.awaitingConfirmation, isFalse);
      });
    },
  );

  test(
    'GivenCheckoutCompleted_WhenNeverSubscribed_ThenPollingStopsAfterTenTries',
    () {
      fakeAsync((async) {
        // Given
        var reads = 0;
        when(() => accounts.mine()).thenAnswer((_) async {
          reads++;
          return Success<CustomerAccount>(_account());
        });
        final container = build();
        final controller = container.read(billingControllerProvider.notifier);

        // When
        unawaited(controller.load(checkoutCompleted: true));
        async.elapse(const Duration(minutes: 5));

        // Then
        expect(reads, 11);
        expect(
          (container.read(
            billingControllerProvider,
          ) as BillingLoaded).awaitingConfirmation,
          isTrue,
        );
        expect(
          (container.read(
            billingControllerProvider,
          ) as BillingLoaded).confirmationStalled,
          isTrue,
        );
      });
    },
  );

  // The banner's account is read again only when the poll saw a change.
  test('GivenPolling_WhenTheAccountIsUnchanged_ThenTheBannerIsNotReread', () {
    fakeAsync((async) {
      // Given
      var reads = 0;
      var builds = 0;
      when(() => accounts.mine()).thenAnswer((_) async {
        reads++;
        return Success<CustomerAccount>(_account(subscribed: reads >= 4));
      });
      final container = testContainer(
        overrides: <Override>[
          customerAccountRepositoryProvider.overrideWithValue(accounts),
          planRepositoryProvider.overrideWithValue(plans),
          billingIsWebProvider.overrideWithValue(true),
          myCustomerAccountProvider.overrideWith((ref) async {
            builds++;
            return null;
          }),
        ],
      );
      container.listen(myCustomerAccountProvider, (_, _) {});
      unawaited(
        container
            .read(billingControllerProvider.notifier)
            .load(checkoutCompleted: true),
      );
      async.elapse(Duration.zero);
      final afterLoad = builds;

      // When it is unchanged for two ticks
      async.elapse(const Duration(seconds: 3));
      async.elapse(const Duration(seconds: 3));

      // Then
      expect(reads, 3);
      expect(builds, afterLoad);

      // And when the third tick sees the subscription
      async.elapse(const Duration(seconds: 3));

      expect(reads, 4);
      expect(builds, afterLoad + 1);
    });
  });

  test('GivenALoadedSuspendedScope_WhenBillingShowsTheAccountRestored_ThenTheScopeIsReadAgain', () async {
    // Given
    final scopes = _MockScopes();
    var suspended = true;
    when(
      () => scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => Success<Scope>(
        Scope(
          id: 's1',
          name: 'Acme',
          description: '',
          customerAccountSuspended: suspended,
        ),
      ),
    );
    final container = testContainer(
      overrides: <Override>[
        customerAccountRepositoryProvider.overrideWithValue(accounts),
        planRepositoryProvider.overrideWithValue(plans),
        billingIsWebProvider.overrideWithValue(true),
        scopeRepositoryProvider.overrideWithValue(scopes),
      ],
    );
    await container.read(scopeDetailControllerProvider('s1').notifier).load();
    container.listen(scopeSuspendedProvider('s1'), (_, _) {});
    expect(await container.read(scopeSuspendedProvider('s1').future), isTrue);

    // When the account is restored and Billing reads it
    suspended = false;
    await container.read(billingControllerProvider.notifier).load();

    // Then a sub-screen that does not load the scope sees it restored
    expect(await container.read(scopeSuspendedProvider('s1').future), isFalse);
  });

  test('GivenPolling_WhenTheContainerIsDisposed_ThenItStops', () {
    fakeAsync((async) {
      // Given
      var reads = 0;
      when(() => accounts.mine()).thenAnswer((_) async {
        reads++;
        return Success<CustomerAccount>(_account());
      });
      final container = build();
      unawaited(
        container
            .read(billingControllerProvider.notifier)
            .load(checkoutCompleted: true),
      );
      async.elapse(const Duration(seconds: 3));

      // When
      container.dispose();
      async.elapse(const Duration(minutes: 5));

      // Then
      expect(reads, 2);
    });
  });

  // The banner of the shell must not outlive what it announced.
  group('the billing banner reads the account again', () {
    CustomerAccount suspended() => CustomerAccount(
      id: 'a1',
      status: CustomerAccountStatus.suspended,
      scopes: 0,
      users: 0,
      complimentary: false,
      createdAt: DateTime.utc(2026, 12, 1),
    );

    test(
      'GivenASuspendedBanner_WhenTheAccountIsLoadedActive_ThenTheBannerGoes',
      () async {
        // Given
        when(() => accounts.mine())
            .thenAnswer((_) async => Success<CustomerAccount>(suspended()));
        final container = build();
        expect(
          (await container.read(myCustomerAccountProvider.future))?.status,
          CustomerAccountStatus.suspended,
        );
        when(() => accounts.mine()).thenAnswer(
          (_) async => Success<CustomerAccount>(_account(subscribed: true)),
        );

        // When
        await container.read(billingControllerProvider.notifier).load();

        // Then
        expect(
          (await container.read(myCustomerAccountProvider.future))?.status,
          CustomerAccountStatus.active,
        );
      },
    );

    test('GivenASuspendedBanner_WhenTheCheckoutPollSeesTheAccountActive_'
        'ThenTheBannerGoes', () {
      fakeAsync((async) {
        // Given
        when(() => accounts.mine())
            .thenAnswer((_) async => Success<CustomerAccount>(suspended()));
        final container = build();
        final controller = container.read(billingControllerProvider.notifier);
        CustomerAccountStatus? seen;
        unawaited(
          container
              .read(myCustomerAccountProvider.future)
              .then((value) => seen = value?.status),
        );
        unawaited(controller.load(checkoutCompleted: true));
        async.flushMicrotasks();
        expect(seen, CustomerAccountStatus.suspended);
        when(() => accounts.mine()).thenAnswer(
          (_) async => Success<CustomerAccount>(_account(subscribed: true)),
        );

        // When
        async.elapse(billingPollInterval * 2);
        unawaited(
          container
              .read(myCustomerAccountProvider.future)
              .then((value) => seen = value?.status),
        );
        async.flushMicrotasks();

        // Then
        expect(seen, CustomerAccountStatus.active);
      });
    });

    test(
      'GivenAPlanChange_WhenItIsSent_ThenTheBannerReadsTheAccountAgain',
      () async {
        // Given
        when(() => accounts.mine())
            .thenAnswer((_) async => Success<CustomerAccount>(suspended()));
        when(() => accounts.changePlan('starter', 'monthly'))
            .thenAnswer((_) async => const Success<String?>(null));
        final container = build();
        final controller = container.read(billingControllerProvider.notifier);
        await controller.load();
        await container.read(myCustomerAccountProvider.future);
        when(() => accounts.mine()).thenAnswer(
          (_) async => Success<CustomerAccount>(_account(subscribed: true)),
        );

        // When
        await controller.changePlan('starter', 'monthly');

        // Then
        expect(
          (await container.read(myCustomerAccountProvider.future))?.status,
          CustomerAccountStatus.active,
        );
      },
    );
  });
}
