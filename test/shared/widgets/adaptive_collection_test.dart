import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/shared/layout/page_layout.dart';
import 'package:heimdall_ui/shared/widgets/adaptive_collection.dart';
import 'package:heimdall_ui/shared/widgets/collection_pager.dart';
import 'package:heimdall_ui/shared/widgets/list_filters.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

/// A minimal item, so the widget's own behavior is what is under test rather
/// than any one feature's entity.
class _Row {
  const _Row(this.name, this.state);

  final String name;
  final String state;
}

const List<_Row> _rows = <_Row>[
  _Row('Acme', 'Active'),
  _Row('Globex', 'Deleted'),
];

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required Size size,
    List<_Row> items = _rows,
    int pageNumber = 1,
    int totalPages = 1,
    bool busy = false,
    bool reservesFloatingAction = false,
    void Function(_Row item)? onTap,
    ValueChanged<int>? onPageChanged,
    ThemeData? theme,
    String? titleLabel,
    String Function(_Row item)? subtitle,
  }) async {
    useWindow(tester, size);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildLightTheme(),
        home: Scaffold(
          body: AdaptiveCollection<_Row>(
            items: items,
            titleLabel: titleLabel ?? 'Name',
            busy: busy,
            reservesFloatingAction: reservesFloatingAction,
            pageNumber: pageNumber,
            totalPages: totalPages,
            totalItems: items.length,
            onPageChanged: onPageChanged ?? (_) {},
            onTap: onTap,
            title: (item) => item.name,
            subtitle: subtitle ?? (item) => 'subtitle',
            columns: <CollectionColumn<_Row>>[
              CollectionColumn<_Row>(
                label: 'State',
                cell: (item) => Text(item.state),
              ),
              CollectionColumn<_Row>(
                label: 'Table only',
                onCard: false,
                cell: (item) => const Text('table-only'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // FR-UX-04 — one declaration, two renderings.
  testWidgets('GivenACompactWindow_WhenRendered_ThenCardsAreUsed', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(400, 900));

    // Then
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.byType(DataTable), findsNothing);
  });

  testWidgets('GivenAnExpandedWindow_WhenRendered_ThenATableIsUsed', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1400, 900));

    // Then
    expect(find.byType(DataTable), findsOneWidget);
  });

  testWidgets('GivenNoTitleLabel_WhenATableIsUsed_ThenTheFirstHeaderIsName', (
    tester,
  ) async {
    // Given
    useWindow(tester, const Size(1400, 900));

    // When
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: AdaptiveCollection<_Row>(
            items: _rows,
            pageNumber: 1,
            totalPages: 1,
            totalItems: _rows.length,
            onPageChanged: (_) {},
            title: (item) => item.name,
            columns: <CollectionColumn<_Row>>[
              CollectionColumn<_Row>(
                label: 'State',
                cell: (item) => Text(item.state),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Name'), findsOneWidget);
  });

  testWidgets('GivenATitleLabel_WhenATableIsUsed_ThenTheFirstHeaderNamesIt', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1400, 900), titleLabel: 'Action');

    // Then
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Name'), findsNothing);
  });

  testWidgets('GivenATableOnlyColumn_WhenCardsAreUsed_ThenItIsOmitted', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(400, 900));

    // Then
    expect(find.text('table-only'), findsNothing);
  });

  testWidgets('GivenATableOnlyColumn_WhenATableIsUsed_ThenItIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1400, 900));

    // Then
    expect(find.text('table-only'), findsNWidgets(2));
  });

  testWidgets('GivenACard_WhenTapped_ThenTheItemIsReported', (tester) async {
    // Given
    _Row? tapped;
    await pump(
      tester,
      size: const Size(400, 900),
      onTap: (item) => tapped = item,
    );

    // When
    await tester.tap(find.text('Globex'));
    await tester.pumpAndSettle();

    // Then
    expect(tapped?.name, 'Globex');
  });

  testWidgets('GivenTheLastPage_WhenRendered_ThenNextIsDisabled', (
    tester,
  ) async {
    // Given / When
    await pump(
      tester,
      size: const Size(1400, 900),
      pageNumber: 3,
      totalPages: 3,
    );

    // Then
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.chevron_right),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenAPageInFlight_WhenRendered_ThenPagingIsDisabled', (
    tester,
  ) async {
    // Given / When
    await pump(
      tester,
      size: const Size(1400, 900),
      pageNumber: 2,
      totalPages: 3,
      busy: true,
    );

    // Then
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.chevron_right),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenAMiddlePage_WhenNextTapped_ThenTheNextPageIsReported', (
    tester,
  ) async {
    // Given
    int? requested;
    await pump(
      tester,
      size: const Size(1400, 900),
      pageNumber: 2,
      totalPages: 5,
      onPageChanged: (page) => requested = page,
    );

    // When
    await tester.tap(
      find.ancestor(
        of: find.byIcon(Icons.chevron_right),
        matching: find.byType(IconButton),
      ),
    );
    await tester.pumpAndSettle();

    // Then
    expect(requested, 3);
  });

  // The pager and a floating action button share the bottom-right corner, and
  // the button is drawn on top.
  testWidgets('GivenAFloatingAction_WhenRendered_ThenThePagerIsClearOfIt', (
    tester,
  ) async {
    // Given / When
    await pump(
      tester,
      size: const Size(1400, 900),
      reservesFloatingAction: true,
    );

    // Then
    expect(
      tester.getBottomRight(find.byIcon(Icons.chevron_right)).dy,
      lessThan(900 - 72),
    );
  });

  testWidgets(
    'GivenALongTitleAndSubtitle_WhenATableIsUsed_ThenBothAreBoundedAndTipped',
    (tester) async {
      // Given
      final name = 'N' * 200;
      final email = '${'e' * 200}@example.com';

      // When
      await pump(
        tester,
        size: const Size(1400, 900),
        items: <_Row>[_Row(name, 'Active')],
        subtitle: (item) => email,
      );

      // Then — one line each, cut short, the whole text a hover away.
      for (final text in <String>[name, email]) {
        final shown = tester.widget<Text>(find.text(text));
        expect(tester.getSize(find.text(text)).width, lessThanOrEqualTo(260));
        expect(shown.maxLines, 1);
        expect(shown.overflow, TextOverflow.ellipsis);
        // Not find.byTooltip: with excludeFromSemantics it matches only the
        // SDK's own Tooltip class, and this one is material_ui's.
        expect(
          find.byWidgetPredicate(
            (widget) => widget is Tooltip && widget.message == text,
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GivenABoundedTitle_WhenReadAloud_ThenTheTitleAndSubtitleAreReadOnce',
    (tester) async {
      // Given
      final semantics = tester.ensureSemantics();

      // When
      await pump(
        tester,
        size: const Size(1400, 900),
        items: const <_Row>[_Row('Acme', 'Active')],
        subtitle: (item) => 'acme@example.com',
      );

      // Then — the tooltip repeats the text on screen, so it is not read.
      for (final text in <String>['Acme', 'acme@example.com']) {
        final data = tester.getSemantics(find.text(text)).getSemanticsData();
        final spoken = '${data.label}\n${data.tooltip}';
        expect(text.allMatches(spoken).length, 1, reason: spoken);
      }
      semantics.dispose();
    },
  );

  testWidgets('GivenALongTitle_WhenCardsAreUsed_ThenItIsShownWhole', (
    tester,
  ) async {
    // Given
    final name = 'N' * 200;

    // When
    await pump(
      tester,
      size: const Size(400, 900),
      items: <_Row>[_Row(name, 'Active')],
    );

    // Then — a card wraps instead, so nothing is hidden there.
    expect(tester.widget<Text>(find.text(name)).maxLines, isNull);
  });

  testWidgets('GivenTheDarkTheme_WhenRendered_ThenTheItemsAreStillShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1400, 900), theme: buildDarkTheme());

    // Then
    expect(find.text('Acme'), findsOneWidget);
  });

  testWidgets(
    'GivenAnExpandedWindow_WhenACollectionIsShown_ThenItIsAtMost1200WideAtTheStartEdge',
    (tester) async {
      // Given / When
      await pump(tester, size: const Size(1600, 900));

      // Then
      // The collection's own column, which the cap constrains; the table inside
      // a horizontal scroll view keeps its natural width and proves nothing.
      final column = find
          .descendant(
            of: find.byType(AdaptiveCollection<_Row>),
            matching: find.byType(Column),
          )
          .first;
      expect(tester.getSize(column).width, 1200);
      final pager = tester.getSize(find.byType(CollectionPager)).width;
      expect(pager, lessThanOrEqualTo(1200));
      // Under the page title, not centred (layout.md, content width).
      expect(tester.getTopLeft(find.byType(CollectionPager)).dx, 0);
    },
  );

  testWidgets(
    'GivenRoomWiderThanTheTable_WhenATableIsUsed_ThenTheTableFillsTheCollection',
    (tester) async {
      // Given / When
      await pump(tester, size: const Size(1000, 900));

      // Then
      // The table uses the width it is given rather than sitting at its
      // natural width in a corner.
      final table = tester.getRect(find.byType(DataTable));
      final collection = tester.getRect(find.byType(AdaptiveCollection<_Row>));
      expect(table.left, collection.left);
      expect(table.width, collection.width);
    },
  );

  testWidgets('GivenATable_WhenRendered_ThenThePagerEndsAtItsRightEdge', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1000, 900));

    // Then
    expect(
      tester.getRect(find.byType(CollectionPager)).right,
      tester.getRect(find.byType(DataTable)).right,
    );
  });

  testWidgets(
    'GivenACompactWindow_WhenCardsAreUsed_ThenTheyStartAtTheCollectionsEdge',
    (tester) async {
      // Given / When
      await pump(tester, size: const Size(360, 900));

      // Then
      // The page's padding is the screen's; the collection adds none of its
      // own, so the cards line up with the filters above them.
      final collection = tester.getRect(find.byType(AdaptiveCollection<_Row>));
      final card = tester.getRect(find.byType(Card).first);
      expect(card.left, collection.left);
      expect(card.right, collection.right);
    },
  );

  testWidgets(
    'GivenMoreRoomThanTheColumnsNeed_WhenATableIsUsed_ThenOnlyTheHeadlineColumnWidens',
    (tester) async {
      // Given
      double gap() =>
          tester.getTopLeft(find.text('Table only')).dx -
          tester.getTopLeft(find.text('State')).dx;
      await pump(tester, size: const Size(800, 900));
      final narrow = gap();

      // When
      await pump(tester, size: const Size(1200, 900));

      // Then
      // The room beyond the columns' own widths goes to the headline, so the
      // other columns stay together at the end of the row.
      expect(gap(), narrow);
    },
  );

  testWidgets(
    'GivenAWindowWiderThanTheList_WhenFiltersSitAboveTheTable_ThenBothStartAtThePageInset',
    (tester) async {
      // Given
      useWindow(tester, const Size(1600, 900));
      final name = TextEditingController();
      addTearDown(name.dispose);

      // When
      // A list screen's body: the filter row, then the collection in the
      // page's side margin.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: <Widget>[
                  ListFilters(
                    fields: <ListSearchField>[
                      ListSearchField(controller: name, label: 'Search'),
                    ],
                    includeDeleted: false,
                    onSearch: () {},
                    onIncludeDeletedChanged: (_) {},
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: pagePadding(context),
                      ),
                      child: AdaptiveCollection<_Row>(
                        items: _rows,
                        titleLabel: 'Name',
                        pageNumber: 1,
                        totalPages: 1,
                        totalItems: _rows.length,
                        onPageChanged: (_) {},
                        title: (item) => item.name,
                        columns: const <CollectionColumn<_Row>>[],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Then
      final field = tester.getTopLeft(find.byType(TextField)).dx;
      expect(field, tester.getTopLeft(find.byType(DataTable)).dx);
      expect(field, BifrostSizes.pageInsetExpanded);
    },
  );
}
