import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/shared/widgets/collection_states.dart';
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

  testWidgets(
    'GivenAFailureWithARetryInFlight_WhenRendered_ThenTheRetryIsVisibleAndDisabled',
    (tester) async {
      await pump(
        tester,
        const CollectionFailed(
          failure: Failure(
            kind: FailureKind.validation,
            errors: <String>['Bad.'],
          ),
          onRetry: null,
        ),
      );

      expect(find.byType(BifrostErrorState), findsOneWidget);
      expect(find.text('Bad.'), findsOneWidget);
      final retry = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Retry'),
      );
      expect(retry.onPressed, isNull);
    },
  );
}
