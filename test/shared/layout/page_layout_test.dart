import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/shared/layout/page_layout.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

const Key _content = ValueKey<String>('content');

void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    useWindow(tester, size);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: child),
      ),
    );
  }

  for (final (width, padding) in <(double, double)>[
    (360, 16),
    (768, 24),
    (1024, 24),
    (1440, 40),
  ]) {
    testWidgets(
      'GivenAWindow${width.toInt()}Wide_WhenThePagePaddingIsRead_ThenItIs${padding.toInt()}',
      (tester) async {
        // Given
        late double read;
        late EdgeInsets insets;

        // When
        await pump(
          tester,
          Size(width, 800),
          Builder(
            builder: (context) {
              read = pagePadding(context);
              insets = pageInsets(context);
              return const SizedBox();
            },
          ),
        );

        // Then
        expect(read, padding);
        expect(insets.left, padding);
        expect(insets.right, padding);
      },
    );
  }

  testWidgets(
    'GivenAWideRoom_WhenAReadingColumnIsLaidOut_ThenItStartsAtTheStartAndIsAtMostReadingMax',
    (tester) async {
      // Given / When
      await pump(
        tester,
        const Size(1600, 800),
        const PageColumn.reading(
          child: SizedBox(key: _content, height: 10, width: double.infinity),
        ),
      );

      // Then
      final rect = tester.getRect(find.byKey(_content));
      expect(rect.left, 0);
      expect(rect.width, BifrostSizes.readingMax);
    },
  );

  testWidgets(
    'GivenAWideRoom_WhenAFormColumnIsLaidOut_ThenItStartsAtTheStartAndIsAtMostFormMax',
    (tester) async {
      // Given / When
      await pump(
        tester,
        const Size(1600, 800),
        const PageColumn.form(
          child: SizedBox(key: _content, height: 10, width: double.infinity),
        ),
      );

      // Then
      final rect = tester.getRect(find.byKey(_content));
      expect(rect.left, 0);
      expect(rect.width, BifrostSizes.formMax);
    },
  );

  testWidgets(
    'GivenARoomWiderThanAList_WhenAListColumnIsLaidOut_ThenItIsCentredAtListMax',
    (tester) async {
      // Given / When
      await pump(
        tester,
        const Size(1600, 800),
        const PageColumn.list(
          child: SizedBox(key: _content, height: 10, width: double.infinity),
        ),
      );

      // Then
      final rect = tester.getRect(find.byKey(_content));
      expect(rect.width, BifrostSizes.listMax);
      expect(rect.center.dx, 800);
    },
  );

  testWidgets(
    'GivenARoomNarrowerThanTheCap_WhenAColumnIsLaidOut_ThenItFillsTheRoom',
    (tester) async {
      // Given / When
      await pump(
        tester,
        const Size(700, 800),
        const PageColumn.reading(
          child: SizedBox(key: _content, height: 10, width: double.infinity),
        ),
      );

      // Then
      expect(tester.getRect(find.byKey(_content)).width, 700);
    },
  );
}
