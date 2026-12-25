import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/features/auth/presentation/auth_heading.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump_app.dart';
import '../../../support/real_metrics.dart';

/// How many lines a heading takes is a question of the real typeface's
/// metrics, so the theme's text is set in the app's typeface as
/// `loadRealMetrics` loads it; the test engine's square glyphs would answer
/// it wrongly.
void main() {
  setUpAll(loadRealMetrics);

  ThemeData theme() {
    final app = buildLightTheme();

    return app.copyWith(
      textTheme: app.textTheme.apply(fontFamily: realMetricsFamily),
    );
  }

  Future<TextStyle?> styleOf(
    WidgetTester tester,
    String text, {
    required Size size,
  }) async {
    useWindow(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[AuthHeading(text)],
            ),
          ),
        ),
      ),
    );

    return tester.widget<Text>(find.text(text)).style;
  }

  TextTheme textTheme(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(AuthHeading))).textTheme;

  testWidgets(
    'GivenAPhone_WhenAHeadingFitsTwoLines_ThenItIsInTheDisplayStyle',
    (tester) async {
      // Given / When
      final style = await styleOf(
        tester,
        'Create your account',
        size: const Size(360, 760),
      );

      // Then
      expect(style, textTheme(tester).displaySmall);
    },
  );

  testWidgets(
    'GivenAPhone_WhenAHeadingWouldTakeThreeLines_ThenItStepsDownToTheHeadline',
    (tester) async {
      // Given / When
      final style = await styleOf(
        tester,
        'Create your administrator account',
        size: const Size(360, 760),
      );

      // Then
      expect(style, textTheme(tester).headlineMedium);
    },
  );

  testWidgets(
    'GivenAWideWindow_WhenALongHeadingIsShown_ThenItKeepsTheDisplayStyle',
    (tester) async {
      // Given / When
      final style = await styleOf(
        tester,
        'Create your administrator account',
        size: const Size(1440, 900),
      );

      // Then
      // Only a compact window steps a heading down.
      expect(style, textTheme(tester).displaySmall);
    },
  );
}
