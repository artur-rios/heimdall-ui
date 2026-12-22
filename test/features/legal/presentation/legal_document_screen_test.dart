import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/legal/presentation/legal_document_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump_app.dart';

void main() {
  setUp(rootBundle.clear);

  /// The first `# ` heading of [asset], read from the file so a revised
  /// version does not break the test.
  String firstHeading(String asset) => RegExp(
    r'^# (.+)$',
    multiLine: true,
  ).firstMatch(File(asset).readAsStringSync())!.group(1)!;

  Future<void> pump(WidgetTester tester, String location) async {
    useWindow(tester, const Size(400, 900));
    final router = GoRouter(
      initialLocation: location,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (c, s) => const Text('home')),
        GoRoute(
          path: termsRoute,
          builder: (c, s) => const LegalDocumentScreen.terms(),
        ),
        GoRoute(
          path: refundsRoute,
          builder: (c, s) => const LegalDocumentScreen.refunds(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  for (final (route, asset, title) in <(String, String, String)>[
    (termsRoute, termsOfServiceAsset, 'Terms of service'),
    (refundsRoute, refundPolicyAsset, 'Refund policy'),
  ]) {
    testWidgets(
      'GivenTheRoute${route.substring(1)}_WhenOpened_ThenItsAssetShows',
      (tester) async {
        // When
        await pump(tester, route);

        // Then
        expect(find.text(title), findsOneWidget);
        expect(
          find.textContaining(firstHeading(asset), findRichText: true),
          findsOneWidget,
        );
        expect(
          find.textContaining('Version 1.1', findRichText: true),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test('GivenSignedOut_WhenOpening${route.substring(1)}_ThenNoRedirect', () {
      // When
      final redirect = redirectFor(
        session: const Unauthenticated(),
        location: route,
      );

      // Then
      expect(redirect, isNull);
    });
  }

  test('GivenTheReviewedTexts_WhenRead_ThenNeitherIsMarkedADraft', () {
    for (final asset in <String>[termsOfServiceAsset, refundPolicyAsset]) {
      final text = File(asset).readAsStringSync();
      expect(text.toLowerCase(), isNot(contains('draft')), reason: asset);
      expect(text, isNot(contains('not in force')), reason: asset);
      expect(text, contains('*Version 1.1 — 17 December 2026*'), reason: asset);
    }
  });

  test('GivenTheTexts_WhenRead_ThenEachNamesMonetaAndStripeAndNotPaddle', () {
    for (final asset in <String>[termsOfServiceAsset, refundPolicyAsset]) {
      final text = File(asset).readAsStringSync();
      expect(text, contains('Moneta, our own billing system'), reason: asset);
      expect(text, contains('Stripe'), reason: asset);
      expect(text.toLowerCase(), isNot(contains('paddle')), reason: asset);
    }
  });
}
