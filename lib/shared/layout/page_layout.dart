import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'breakpoints.dart';

/// The window class the page is laid out for, by Heimdall's own breakpoints
/// (1024 is still medium here, where the package would call it expanded).
BifrostWindowClass windowClassOf(Breakpoint breakpoint) => switch (breakpoint) {
  Breakpoint.compact => BifrostWindowClass.compact,
  Breakpoint.medium => BifrostWindowClass.medium,
  Breakpoint.expanded => BifrostWindowClass.expanded,
};

/// The page's side margin: the package's page inset for the window class.
/// The shell lines the toolbar's title up with it, and every screen's content
/// starts at it, so a title, a listing, its filters, a record and a form all
/// share one left edge.
double pagePadding(BuildContext context) =>
    bifrostPageInset(windowClassOf(context.breakpoint));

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

/// A page's content column, at most a width the package sets, at the page's
/// start edge under the toolbar's title whatever the window's width: a record
/// ([PageColumn.reading]), a form ([PageColumn.form]) and a listing
/// ([PageColumn.list]) alike.
class PageColumn extends StatelessWidget {
  /// A record or the profile: at most [BifrostSizes.readingMax] wide.
  const PageColumn.reading({required this.child, super.key})
    : maxWidth = BifrostSizes.readingMax;

  /// A form: one column, at most [BifrostSizes.formMax] wide.
  const PageColumn.form({required this.child, super.key})
    : maxWidth = BifrostSizes.formMax;

  /// A listing or a dashboard: at most [BifrostSizes.listMax] wide.
  const PageColumn.list({required this.child, super.key})
    : maxWidth = BifrostSizes.listMax;

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// A form's fields inside a wider card or column: at most
/// [BifrostSizes.formMax] wide, at the start of the room they are given, so a
/// record's values read as a form in view mode and in edit mode alike.
class FieldColumn extends StatelessWidget {
  const FieldColumn({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
      child: child,
    ),
  );
}

/// The padding that makes a scrolling list of [width] a reading column: the
/// page's insets, with the end side grown so that the content is at most
/// [BifrostSizes.readingMax] wide from the start edge. The list itself keeps
/// its full width, so its scroll bar stays at the edge of the page.
EdgeInsetsDirectional readingListInsets(BuildContext context, double width) {
  final insets = pageInsets(context);
  final side = insets.left;
  final end = math.max(side, width - side - BifrostSizes.readingMax);

  return EdgeInsetsDirectional.fromSTEB(side, insets.top, end, insets.bottom);
}
