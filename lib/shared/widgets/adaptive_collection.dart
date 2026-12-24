import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/breakpoints.dart';
import 'collection_pager.dart';

/// One column of a collection, and how to read it off an item.
///
/// FR-UX-04: a listing declares its columns once, and the same declaration
/// produces the cards a compact window shows and the table a wider one does.
class CollectionColumn<T> {
  const CollectionColumn({
    required this.label,
    required this.cell,
    this.onCard = true,
  });

  final String label;

  /// What this column shows for [item]. A widget rather than a string so a
  /// column can be a chip or an icon where that reads better.
  final Widget Function(T item) cell;

  /// Whether the column also appears on the card. A card with every column is
  /// a table in disguise, so a listing may keep some columns to the table.
  final bool onCard;
}

/// Renders a collection as cards on a compact window and as a table otherwise.
///
/// Paging is the API's, so this takes the page it was handed and reports which
/// page was asked for next; it never slices the list itself.
class AdaptiveCollection<T> extends StatelessWidget {
  const AdaptiveCollection({
    required this.items,
    required this.columns,
    required this.title,
    required this.pageNumber,
    required this.totalPages,
    required this.totalItems,
    required this.onPageChanged,
    this.subtitle,
    this.titleLabel = 'Name',
    this.onTap,
    this.busy = false,
    this.reservesFloatingAction = false,
    super.key,
  });

  final List<T> items;
  final List<CollectionColumn<T>> columns;

  /// The item's headline, which is the card's title and the table's first cell.
  final String Function(T item) title;

  /// The table's header over [title], for a listing whose headline is not a
  /// name.
  final String titleLabel;
  final String Function(T item)? subtitle;
  final void Function(T item)? onTap;

  final int pageNumber;
  final int totalPages;
  final int totalItems;
  final ValueChanged<int> onPageChanged;

  /// Disables the paging controls while a page is in flight, so a fast tap
  /// cannot queue two requests.
  final bool busy;

  /// Whether the screen hosting this collection shows a floating action
  /// button. Both sit in the bottom-right corner, and the button is drawn over
  /// the pager — which would leave the next-page control unreachable.
  final bool reservesFloatingAction;

  @override
  Widget build(BuildContext context) => Align(
    // However wide the window, the list stays readable: at most
    // [BifrostSizes.listMax], centred in the panel.
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: BifrostSizes.listMax),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: context.breakpoint == Breakpoint.compact
                ? _cards(context)
                : _table(context),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: reservesFloatingAction ? 72 : 0),
            child: CollectionPager(
              pageNumber: pageNumber,
              totalPages: totalPages,
              totalItems: totalItems,
              onPageChanged: busy ? null : onPageChanged,
            ),
          ),
        ],
      ),
    ),
  );

  // The page's side margin is the screen's: the collection adds none of its
  // own, so its cards and table line up with the filters above them.
  Widget _cards(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s12),
    itemCount: items.length,
    itemBuilder: (context, index) {
      final item = items[index];
      final onCard = columns.where((column) => column.onCard);

      return Card(
        margin: const EdgeInsets.only(bottom: BifrostSpace.s8),
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(item),
          child: Padding(
            padding: const EdgeInsets.all(BifrostSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title(item),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (subtitle case final String Function(T) read) ...<Widget>[
                  const SizedBox(height: BifrostSpace.s4),
                  // Secondary to the title, as under the table's headline.
                  Text(
                    read(item),
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: BifrostColors.of(context).muted),
                  ),
                ],
                for (final column in onCard) ...<Widget>[
                  const SizedBox(height: BifrostSpace.s8),
                  // A Wrap rather than a Row: at a large text size the label
                  // and the value no longer fit side by side, and the value
                  // drops under the label rather than running off the card.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${column.label}: ',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      column.cell(item),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _table(BuildContext context) {
    final theme = Theme.of(context);
    final muted = BifrostColors.of(context).muted;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s12),
      child: LayoutBuilder(
        // The table fills the collection's width, and scrolls sideways only
        // when its columns need more than that.
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: _dataTable(theme, muted),
          ),
        ),
      ),
    );
  }

  Widget _dataTable(ThemeData theme, Color muted) => DataTable(
    showCheckboxColumn: false,
    // A row grows to fit a cell that wraps, rather than clipping it; a row
    // that fits keeps the usual height.
    dataRowMaxHeight: double.infinity,
    columns: <DataColumn>[
      // The headline's column takes the room the table has beyond its
      // columns' own widths; the others keep theirs.
      DataColumn(
        label: Text(titleLabel),
        columnWidth: const IntrinsicColumnWidth(flex: 1),
      ),
      for (final column in columns)
        DataColumn(
          label: Text(column.label),
          columnWidth: const IntrinsicColumnWidth(),
        ),
    ],
    rows: <DataRow>[
      for (final item in items)
        DataRow(
          onSelectChanged: onTap == null ? null : (_) => onTap!(item),
          cells: <DataCell>[
            DataCell(
              // A headline can be as long as whoever named the record
              // liked, and the widest cell sets the column for every row,
              // pushing the other columns off the window. So the headline
              // is cut short, with the whole text in a tooltip.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _titleMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _OneLine(title(item), style: theme.textTheme.titleMedium),
                    if (subtitle case final String Function(T) read)
                      _OneLine(
                        read(item),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            for (final column in columns) DataCell(column.cell(item)),
          ],
        ),
    ],
  );
}

/// The widest the table's headline column grows.
const double _titleMaxWidth = 260;

/// A single line cut short with an ellipsis, the whole text in a tooltip.
///
/// The tooltip repeats the text, which screen readers already read whole, so
/// it is kept out of the semantics tree.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: text,
    excludeFromSemantics: true,
    child: Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}
