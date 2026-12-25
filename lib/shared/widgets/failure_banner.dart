import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/result/result.dart';

/// Says that the API could not be reached, and offers the only action that
/// helps. A transport failure carries no errors of the API's own, so there is
/// nothing of its to render here.
class RetryBanner extends StatelessWidget {
  const RetryBanner({required this.onRetry, super.key});

  /// `null` while a retry is already in flight, which disables the control.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);

    // A live region, so a screen reader announces the failure when it appears
    // rather than leaving it to be found.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(BifrostSpace.s12),
        decoration: BoxDecoration(
          color: colors.tint(colors.error),
          borderRadius: BorderRadius.circular(BifrostRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _WithIcon(
              colors.error,
              Text(kUnreachableMessage, style: TextStyle(color: colors.error)),
            ),
            const SizedBox(height: BifrostSpace.s8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onRetry, child: const Text('Retry')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the API's own error strings, unaltered, so what a user reads matches
/// what an operator finds in the API's logs.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({required this.failure, super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);
    final messages = failure.errors.isNotEmpty
        ? failure.errors
        : <String>[failure.displayMessage];

    // A live region, so a screen reader announces the API's refusal when it
    // appears rather than leaving it to be found.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(BifrostSpace.s12),
        decoration: BoxDecoration(
          color: colors.tint(colors.error),
          borderRadius: BorderRadius.circular(BifrostRadius.card),
        ),
        child: _WithIcon(
          colors.error,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final message in messages)
                Text(message, style: TextStyle(color: colors.error)),
              // Only with the API's own errors: otherwise the single message
              // is displayMessage, which already carries the hint.
              if (failure.errors.isNotEmpty)
                if (failure.retryHint case final String hint)
                  Text(hint, style: TextStyle(color: colors.error)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A banner's text with the mark that says it is a failure, so the meaning
/// never rests on the colour alone. The mark is decorative: the text is what a
/// screen reader reads.
class _WithIcon extends StatelessWidget {
  const _WithIcon(this.color, this.child);

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    // Flexible rather than Expanded, so the row needs no bounded width: it
    // shrinks to its text, and wraps the text when the width is bounded.
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      ExcludeSemantics(child: Icon(Icons.error_outline, color: color)),
      const SizedBox(width: BifrostSpace.s12),
      Flexible(child: child),
    ],
  );
}
