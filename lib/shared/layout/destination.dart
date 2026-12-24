import 'package:material_ui/material_ui.dart';

/// The bottom bar's last item when the destinations do not all fit; it opens
/// the rest. The app's texts are English literals, so this is one too.
const String moreLabel = 'More';

/// One entry in the application's navigation.
class AppDestination {
  const AppDestination({
    required this.label,
    required this.icon,
    required this.route,
    this.selectedIcon,
  });

  final String label;
  final IconData icon;

  /// The filled variant shown while this destination is the current one, so
  /// the selection reads by shape as well as by color.
  final IconData? selectedIcon;
  final String route;
}
