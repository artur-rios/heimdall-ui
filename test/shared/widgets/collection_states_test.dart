import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/shared/widgets/collection_states.dart';
import 'package:heimdall_ui/shared/widgets/failure_banner.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'GivenAnEmptyCollection_WhenRendered_ThenItUsesBifrostsEmptyState',
    (tester) async {
      await pump(
        tester,
        CollectionEmpty(
          title: 'Nothing yet',
          message: 'Create one.',
          actionLabel: 'Create',
          onAction: () {},
        ),
      );

      expect(find.byType(BifrostEmptyState), findsOneWidget);
      expect(find.text('Nothing yet'), findsOneWidget);
      expect(find.text('Create one.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Create'), findsOneWidget);
    },
  );

  const validation = Failure(
    kind: FailureKind.validation,
    errors: <String>['Bad.'],
  );

  testWidgets(
    'GivenAFailureWithARetryInFlight_WhenRendered_ThenTheBannerAndADisabledRetryShow',
    (tester) async {
      await pump(
        tester,
        const CollectionFailed(failure: validation, onRetry: null),
      );

      expect(find.text('Bad.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ErrorBanner),
          matching: find.byIcon(Icons.error_outline),
        ),
        findsOneWidget,
      );
      expect(find.byType(BifrostErrorState), findsNothing);
      final retry = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Retry'),
      );
      expect(retry.onPressed, isNull);
    },
  );

  testWidgets('GivenAFailure_WhenRetryIsTapped_ThenItAsksAgain', (
    tester,
  ) async {
    var retried = 0;
    await pump(
      tester,
      CollectionFailed(failure: validation, onRetry: () => retried++),
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));

    expect(retried, 1);
  });

  testWidgets(
    'GivenANetworkFailure_WhenRendered_ThenTheRetryBannerOffersItsOwnRetry',
    (tester) async {
      var retried = 0;
      await pump(
        tester,
        CollectionFailed(
          failure: const Failure(kind: FailureKind.network, errors: <String>[]),
          onRetry: () => retried++,
        ),
      );

      expect(find.byType(RetryBanner), findsOneWidget);
      expect(find.text(kUnreachableMessage), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      expect(retried, 1);
    },
  );

  testWidgets('GivenAPaymentRequiredFailure_WhenRendered_ThenThereIsNoRetry', (
    tester,
  ) async {
    await pump(
      tester,
      CollectionFailed(
        failure: const Failure(
          kind: FailureKind.paymentRequired,
          errors: <String>['Suspended.'],
        ),
        onRetry: () {},
      ),
    );

    expect(find.text('Suspended.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });
}
