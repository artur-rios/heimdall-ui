import 'package:material_ui/material_ui.dart';

/// Heimdall's mark — the shield with a keyhole from `web/favicon.svg` — drawn
/// in the theme's colors rather than loaded as an image, so it follows the
/// light and dark schemes and needs no asset.
class HeimdallMark extends StatelessWidget {
  const HeimdallMark({
    required this.size,
    this.background,
    this.shield,
    this.keyhole,
    super.key,
  });

  /// The side of the square the mark is drawn in.
  final double size;

  /// The rounded square behind the shield; `null` draws none.
  final Color? background;

  /// The shield; the scheme's `onPrimary` when `null`.
  final Color? shield;

  /// The keyhole; the scheme's `primary` when `null`.
  final Color? keyhole;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Heimdall',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _MarkPainter(
            background: background,
            shield: shield ?? scheme.onPrimary,
            keyhole: keyhole ?? scheme.primary,
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.background,
    required this.shield,
    required this.keyhole,
  });

  final Color? background;
  final Color shield;
  final Color keyhole;

  @override
  void paint(Canvas canvas, Size size) {
    // The favicon's 64-unit view box, scaled to the square.
    canvas.scale(size.width / 64);

    if (background case final Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 64, 64),
          const Radius.circular(14),
        ),
        Paint()..color = color,
      );
    }

    final shieldPath = Path()
      ..moveTo(32, 8)
      ..lineTo(52, 15)
      ..lineTo(52, 31)
      ..cubicTo(52, 44, 43.5, 53, 32, 57)
      ..cubicTo(20.5, 53, 12, 44, 12, 31)
      ..lineTo(12, 15)
      ..close();
    canvas.drawPath(shieldPath, Paint()..color = shield);

    final hole = Paint()..color = keyhole;
    canvas
      ..drawCircle(const Offset(32, 28), 6, hole)
      ..drawPath(
        Path()
          ..moveTo(28.5, 31)
          ..lineTo(35.5, 31)
          ..lineTo(37.5, 44)
          ..lineTo(26.5, 44)
          ..close(),
        hole,
      );
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.background != background ||
      old.shield != shield ||
      old.keyhole != keyhole;
}
