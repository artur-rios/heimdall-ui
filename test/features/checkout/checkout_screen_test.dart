import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/router.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/checkout/checkout_providers.dart';
import 'package:heimdall_ui/features/checkout/domain/hosted_checkout.dart';
import 'package:heimdall_ui/features/checkout/paddle/paddle_hosted_checkout.dart';
import 'package:heimdall_ui/features/checkout/presentation/checkout_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

class _FakeCheckout implements HostedCheckout {
  _FakeCheckout({this.configured = true, this.failures = 0});

  /// How many calls to [open] fail before one succeeds.
  int failures;

  @override
  final bool configured;

  Uri? openedWith;
  void Function()? close;

  @override
  Future<void> open({
    required Uri successUrl,
    required void Function() onClosed,
  }) async {
    if (failures > 0) {
      failures--;
      throw StateError('The script could not be loaded.');
    }

    openedWith = successUrl;
    close = onClosed;
  }
}

GoRouter _router(ProviderContainer container) => GoRouter(
  initialLocation: '$checkoutRoute?_ptxn=txn_1',
  routes: <RouteBase>[
    GoRoute(
      path: checkoutRoute,
      builder: (context, state) => CheckoutScreen(
        isWeb: true,
        baseUri: Uri.parse('https://id.example.com/checkout?_ptxn=txn_1'),
      ),
    ),
    GoRoute(
      path: '/billing',
      builder: (context, state) => const Text('Billing page'),
    ),
  ],
);

void main() {
  testWidgets(
    'givenAConfiguredCheckout_whenShown_thenItIsOpenedWithTheSuccessUrl',
    (tester) async {
      final checkout = _FakeCheckout();

      await pumpApp(
        tester,
        routerFor: _router,
        settle: false,
        overrides: [hostedCheckoutProvider.overrideWithValue(checkout)],
      );
      await tester.pump();
      await tester.pump();

      expect(
        checkout.openedWith,
        Uri.parse('https://id.example.com/billing?checkout=completed'),
      );
      expect(find.text('Opening the secure checkout…'), findsOneWidget);
    },
  );

  testWidgets(
    'givenAnUnconfiguredCheckout_whenShown_thenItSaysCheckoutIsNotSetUp',
    (tester) async {
      final checkout = _FakeCheckout(configured: false);

      await pumpApp(
        tester,
        routerFor: _router,
        overrides: [hostedCheckoutProvider.overrideWithValue(checkout)],
      );

      expect(find.text("Checkout isn't set up here."), findsOneWidget);
      expect(find.text('Billing'), findsOneWidget);
      expect(checkout.openedWith, isNull);
    },
  );

  testWidgets('givenTheCheckoutCloses_whenClosed_thenBillingIsShown', (
    tester,
  ) async {
    final checkout = _FakeCheckout();

    await pumpApp(
      tester,
      routerFor: _router,
      settle: false,
      overrides: [hostedCheckoutProvider.overrideWithValue(checkout)],
    );
    await tester.pump();
    await tester.pump();

    checkout.close!();
    await tester.pumpAndSettle();

    expect(find.text('Billing page'), findsOneWidget);
  });

  testWidgets(
    'givenTheCheckoutFailsToOpen_whenShown_thenItSaysSoAndTryAgainOpensIt',
    (tester) async {
      final checkout = _FakeCheckout(failures: 1);

      await pumpApp(
        tester,
        routerFor: _router,
        settle: false,
        overrides: [hostedCheckoutProvider.overrideWithValue(checkout)],
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text("The secure checkout couldn't be loaded."),
        findsOneWidget,
      );
      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Opening the secure checkout…'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();

      expect(checkout.openedWith, isNotNull);
      expect(find.text('Opening the secure checkout…'), findsOneWidget);
    },
  );

  testWidgets('givenNotTheWeb_whenShown_thenItSaysItOpensInTheBrowser', (
    tester,
  ) async {
    await pumpApp(
      tester,
      home: const CheckoutScreen(isWeb: false),
      overrides: [hostedCheckoutProvider.overrideWithValue(_FakeCheckout())],
    );

    expect(find.text('Checkout opens in your browser.'), findsOneWidget);
  });

  test('givenSignedOut_whenCheckoutIsOpened_thenTheRouteIsPublic', () {
    final redirect = redirectFor(
      session: const Unauthenticated(),
      location: '$checkoutRoute?_ptxn=txn_1',
    );

    expect(checkoutRoute, '/checkout');
    expect(redirect, isNull);
  });

  test(
    'givenPaddleSelected_whenTheProviderIsRead_thenThePaddleCheckoutIsAnswered',
    () {
      ProviderContainer containerFor(String? provider) => testContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig(
              apiBaseUrl: 'http://localhost',
              billingProvider: provider,
              paddleClientToken: 'test_token',
              paddleEnvironment: 'sandbox',
            ),
          ),
        ],
      );

      expect(
        containerFor('paddle').read(hostedCheckoutProvider),
        isA<PaddleHostedCheckout>(),
      );
      expect(containerFor(null).read(hostedCheckoutProvider).configured, false);
      expect(
        containerFor('other').read(hostedCheckoutProvider),
        isNot(isA<PaddleHostedCheckout>()),
      );
    },
  );
}
