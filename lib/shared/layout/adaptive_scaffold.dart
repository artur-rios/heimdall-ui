import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'breakpoints.dart';
import 'destination.dart';

/// The application shell: Bifrost's, so a phone gets a bottom bar with a
/// "More" item, a tablet a collapsed rail and a desktop a sidebar, the content
/// always on a floating panel from the tablet up.
///
/// Screens are handed a [body] and never think about navigation themselves,
/// which is what keeps one layout decision in one place. The window class is
/// Heimdall's own (`breakpoints.dart`), not the one Bifrost would read from
/// the width: a window exactly 1024 wide is still medium here.
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.title,
    this.leading,
    this.actions,
    this.floatingActionButton,
    super.key,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? title;

  /// What sits before the title — a way back, on a screen below a destination.
  final Widget? leading;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final appBar = (title != null || actions != null || leading != null)
        ? AppBar(leading: leading, title: title, actions: actions)
        : null;

    return BifrostScaffold(
      destinations: <BifrostDestination>[
        for (final destination in destinations)
          BifrostDestination(
            icon: destination.icon,
            selectedIcon: destination.selectedIcon,
            label: destination.label,
          ),
      ],
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      windowClass: switch (context.breakpoint) {
        Breakpoint.compact => BifrostWindowClass.compact,
        Breakpoint.medium => BifrostWindowClass.medium,
        Breakpoint.expanded => BifrostWindowClass.expanded,
      },
      moreLabel: moreLabel,
      appBar: appBar,
      brand: const _Brand(),
      floatingActionButton: floatingActionButton,
      body: body,
    );
  }
}

/// The mark and the name at the top of the sidebar.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Image.asset(
          'assets/brand/mark.png',
          width: BifrostSpace.s32,
          height: BifrostSpace.s32,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: BifrostSpace.s12),
        // The name is part of the logo: it grows with the text up to the
        // factor the rail's labels are clamped at, and ends in an ellipsis
        // rather than overflowing the sidebar beyond it.
        Flexible(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Text(
              'Heimdall',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ],
    );
  }
}
