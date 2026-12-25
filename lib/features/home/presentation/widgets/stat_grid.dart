import 'package:material_ui/material_ui.dart';

/// Lays the tiles out in as many columns as the width allows, never letting a
/// tile shrink below [minTileWidth].
///
/// The default is the width below which a tile stacks its icon over its text:
/// a phone then shows one tile per row, in the tile's row form, rather than two
/// squeezed tiles whose wrapped captions leave a row at uneven heights, and
/// whose 126 px of text at 360 cuts a figure such as "Unreachable".
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children, this.minTileWidth = 200});

  final List<Widget> children;
  final double minTileWidth;

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fit = ((constraints.maxWidth + _gap) / (minTileWidth + _gap))
          .floor();
      final columns = fit.clamp(1, 3);
      final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;

      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: <Widget>[
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
