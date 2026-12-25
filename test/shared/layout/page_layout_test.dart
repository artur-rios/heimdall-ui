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

  // The side inset is the package's, in the window class Heimdall's own
  // breakpoints decide (1024 is still medium here); the ends are a little
  // less in a compact window, where the toolbar is short.
  for (final (width, side, ends) in <(double, double, double)>[
    (360, BifrostSizes.pageInsetCompact, BifrostSpace.s16),
    (599, BifrostSizes.pageInsetCompact, BifrostSpace.s16),
    (600, BifrostSizes.pageInsetMedium, BifrostSpace.s24),
    (768, BifrostSizes.pageInsetMedium, BifrostSpace.s24),
    (1024, BifrostSizes.pageInsetMedium, BifrostSpace.s24),
    (1025, BifrostSizes.pageInsetExpanded, BifrostSpace.s24),
    (1440, BifrostSizes.pageInsetExpanded, BifrostSpace.s24),
  ]) {
    testWidgets(
      'GivenAWindow${width.toInt()}Wide_WhenThePageInsetsAreRead_ThenTheSidesAre${side.toInt()}AndTheEnds${ends.toInt()}',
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
        expect(read, side);
        expect(insets, EdgeInsets.fromLTRB(side, ends, side, ends));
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
    'GivenARoomWiderThanAList_WhenAListColumnIsLaidOut_ThenItStartsAtTheStartAndIsAtMostListMax',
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
      expect(rect.left, 0);
      expect(rect.width, BifrostSizes.listMax);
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

  for (final (width, left, contentWidth) in <(double, double, double)>[
    (1600, BifrostSizes.pageInsetExpanded, BifrostSizes.readingMax),
    (700, BifrostSizes.pageInsetMedium, 700 - 2 * BifrostSizes.pageInsetMedium),
  ]) {
    testWidgets(
      'GivenAListViewInAWindow${width.toInt()}Wide_WhenPaddedToAReadingColumn_ThenItsContentStartsAtTheInsetAndIsAtMostReadingMax',
      (tester) async {
        // Given / When
        await pump(
          tester,
          Size(width, 800),
          LayoutBuilder(
            builder: (context, constraints) => ListView(
              padding: readingListInsets(context, constraints.maxWidth),
              children: const <Widget>[SizedBox(key: _content, height: 10)],
            ),
          ),
        );

        // Then
        // The list itself, and so its scroll bar, still spans the room.
        expect(tester.getSize(find.byType(ListView)).width, width);
        final rect = tester.getRect(find.byKey(_content));
        expect(rect.left, left);
        expect(rect.width, contentWidth);
      },
    );
  }
}
