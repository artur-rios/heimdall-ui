import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'breakpoints.dart';

/// The page's side margin: 16 in a compact window, 24 in a medium one, 40 in
/// an expanded one. Every screen's content starts at it, so a listing, its
/// filters, a record and a form all share one left edge.
double pagePadding(BuildContext context) => switch (context.breakpoint) {
  Breakpoint.compact => BifrostSpace.s16,
  Breakpoint.medium => BifrostSpace.s24,
  Breakpoint.expanded => BifrostSpace.s40,
};

/// The padding round a scrolling page's content: the side margin at either
/// side, and a little less above and below in a compact window, where the
/// toolbar is short.
EdgeInsets pageInsets(BuildContext context) {
  final side = pagePadding(context);
  final ends = context.breakpoint == Breakpoint.compact
      ? BifrostSpace.s16
      : BifrostSpace.s24;

  return EdgeInsets.fromLTRB(side, ends, side, ends);
}

/// A page's content column, at most [maxWidth] wide.
///
/// A record or a form starts at the page's start edge, under the toolbar's
/// title, whatever the window's width ([PageColumn.reading],
/// [PageColumn.form]); a listing fills its room up to
/// [BifrostSizes.listMax] and is centred beyond it ([PageColumn.list]).
class PageColumn extends StatelessWidget {
  const PageColumn({
    required this.maxWidth,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
    super.key,
  });

  /// A record or the profile: at most [BifrostSizes.readingMax] wide.
  const PageColumn.reading({required this.child, super.key})
    : maxWidth = BifrostSizes.readingMax,
      alignment = AlignmentDirectional.topStart;

  /// A form: one column, at most [BifrostSizes.formMax] wide.
  const PageColumn.form({required this.child, super.key})
    : maxWidth = BifrostSizes.formMax,
      alignment = AlignmentDirectional.topStart;

  /// A listing or a dashboard: at most [BifrostSizes.listMax] wide, centred
  /// in a window wider than that.
  const PageColumn.list({required this.child, super.key})
    : maxWidth = BifrostSizes.listMax,
      alignment = AlignmentDirectional.topCenter;

  final double maxWidth;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
