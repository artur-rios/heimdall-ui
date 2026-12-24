import 'package:material_ui/material_ui.dart';

import '../../../shared/layout/breakpoints.dart';

/// An auth screen's heading, in the display style.
///
/// In a compact window a heading the display style would wrap to three lines
/// or more steps down to the headline style, so it does not push the form
/// below the fold or break a long word.
class AuthHeading extends StatelessWidget {
  const AuthHeading(this.text, {super.key});

  final String text;

  /// The most lines the display style may take before it steps down.
  static const int _maxDisplayLines = 2;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (context.breakpoint != Breakpoint.compact) {
      return Text(text, style: textTheme.displaySmall);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: textTheme.displaySmall),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: _maxDisplayLines,
        )..layout(maxWidth: constraints.maxWidth);
        final tooLong = painter.didExceedMaxLines;
        painter.dispose();

        return Text(
          text,
          style: tooLong ? textTheme.headlineMedium : textTheme.displaySmall,
        );
      },
    );
  }
}
