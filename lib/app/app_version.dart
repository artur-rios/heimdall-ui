import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/layout/breakpoints.dart';

/// The release this build is, as `pubspec.yaml`'s `version:` names it.
///
/// Kept as a constant rather than read from the platform at runtime, so every
/// target shows it synchronously and the web build needs no `version.json`
/// round trip. `test/app/app_version_test.dart` fails when it, `pubspec.yaml`,
/// and the newest release in CHANGELOG.md disagree — which is what keeps the
/// three in step when a release is finalized.
const String appVersion = '5.0.0';

/// How the version is written wherever it is shown.
const String appVersionLabel = 'Heimdall UI v$appVersion';

/// The slim strip at the bottom of every screen that says which release is
/// running — the first thing to ask when someone reports a problem.
class AppVersionFooter extends StatelessWidget {
  const AppVersionFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = BifrostColors.of(context);
    final compact = context.breakpoint == Breakpoint.compact;

    return Material(
      // From medium up the panels float over the ground, and the footer is
      // part of it, with no line of its own; a phone's content is edge to edge
      // on the background, and the footer is set off from it by a line.
      color: compact ? colors.background : colors.ground,
      child: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: compact
              ? BoxDecoration(
                  border: Border(
                    top: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                )
              : null,
          child: Text(
            appVersionLabel,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
