import 'package:material_ui/material_ui.dart';

/// The widest the public page's content runs.
const double welcomeMaxWidth = 1120;

/// The window classes the public page lays out for.
enum WelcomeWidth {
  compact,
  medium,
  expanded;

  static WelcomeWidth of(double width) => switch (width) {
    < 600 => WelcomeWidth.compact,
    < 960 => WelcomeWidth.medium,
    _ => WelcomeWidth.expanded,
  };

  /// The horizontal padding of a section.
  double get gutter => this == WelcomeWidth.compact ? 20 : 32;

  /// The vertical padding of a section.
  double get band => this == WelcomeWidth.compact ? 56 : 88;
}

/// A full-width band of the page with its content centred and capped at
/// [welcomeMaxWidth].
class WelcomeBand extends StatelessWidget {
  const WelcomeBand({
    required this.child,
    this.color,
    this.gradient,
    this.vertical,
    super.key,
  });

  final Widget child;
  final Color? color;
  final Gradient? gradient;

  /// The band's vertical padding, when not the width class's.
  final double? vertical;

  @override
  Widget build(BuildContext context) {
    final width = WelcomeWidth.of(MediaQuery.sizeOf(context).width);

    return DecoratedBox(
      decoration: BoxDecoration(color: color, gradient: gradient),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: width.gutter,
          vertical: vertical ?? width.band,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: welcomeMaxWidth),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A section's heading and its line beneath, centred.
class WelcomeSectionHeading extends StatelessWidget {
  const WelcomeSectionHeading({
    required this.title,
    required this.subtitle,
    this.color,
    super.key,
  });

  final String title;
  final String subtitle;

  /// The text's color, when not the theme's.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact =
        WelcomeWidth.of(MediaQuery.sizeOf(context).width) ==
        WelcomeWidth.compact;

    return Column(
      children: <Widget>[
        Text(
          title,
          textAlign: TextAlign.center,
          style:
              (compact
                      ? theme.textTheme.headlineMedium
                      : theme.textTheme.displaySmall)
                  ?.copyWith(fontWeight: FontWeight.w700, color: color),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: color ?? theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

/// A button style that does not stretch: the app's filled buttons fill their
/// width by default, which a row of buttons cannot do.
ButtonStyle welcomeButtonStyle(
  BuildContext context, {
  Color? background,
  Color? foreground,
}) => FilledButton.styleFrom(
  minimumSize: const Size(0, 52),
  padding: const EdgeInsets.symmetric(horizontal: 24),
  backgroundColor: background,
  foregroundColor: foreground,
  textStyle: _buttonText(context),
);

TextStyle? _buttonText(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w600);

/// A soft shadow under a raised card, in the brand's tone.
List<BoxShadow> welcomeShadow(ColorScheme scheme, {double strength = 1}) =>
    <BoxShadow>[
      BoxShadow(
        color: scheme.primary.withValues(alpha: 0.14 * strength),
        blurRadius: 40,
        offset: const Offset(0, 16),
      ),
    ];

/// The outlined counterpart of [welcomeButtonStyle].
ButtonStyle welcomeOutlinedStyle(BuildContext context, {Color? foreground}) =>
    OutlinedButton.styleFrom(
      minimumSize: const Size(0, 52),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      foregroundColor: foreground,
      side: foreground == null ? null : BorderSide(color: foreground),
      textStyle: _buttonText(context),
    );
