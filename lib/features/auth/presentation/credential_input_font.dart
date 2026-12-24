import 'package:material_ui/material_ui.dart';

/// The typeface of the sign-in page's real HTML inputs, in CSS, taken from
/// the theme's text style for what a field holds.
///
/// Flutter draws every other text with the bundled Geist, which is not a CSS
/// font in the page: without its own `@font-face` an input would show what it
/// holds in the system's typeface. The system's stack stays after it, for a
/// file that does not load.
class CredentialInputFont {
  /// The CSS for [style]: its family, size, line height, weight and letter
  /// spacing, with the defaults the inputs had before for what it leaves out.
  CredentialInputFont.of(TextStyle style)
    : _family = style.fontFamily,
      family = <String>[
        if (style.fontFamily case final family?) '"$family"',
        _systemStack,
      ].join(', '),
      size = '${style.fontSize ?? 16.0}px',
      lineHeight = switch (style.height) {
        final height? => '${(style.fontSize ?? 16.0) * height}px',
        null => '24px',
      },
      weight = '${(style.fontWeight ?? FontWeight.w400).value}',
      letterSpacing = switch (style.letterSpacing) {
        final spacing? => '${spacing}px',
        null => 'normal',
      };

  /// The bundled face of the body text's weight, as Flutter's asset manager
  /// names it.
  static const String asset = 'packages/bifrost_ui/fonts/Geist-Regular.ttf';

  /// What the inputs showed before the app had a typeface of its own.
  static const String _systemStack =
      'Roboto, system-ui, -apple-system, "Segoe UI", sans-serif';

  final String? _family;

  /// The `font-family` value: the theme's family first, then the system's.
  final String family;

  /// The `font-size` value.
  final String size;

  /// The `line-height` value.
  final String lineHeight;

  /// The `font-weight` value.
  final String weight;

  /// The `letter-spacing` value; the browser's own when the style sets none.
  final String letterSpacing;

  /// The `@font-face` rule that makes the theme's family a CSS font, read
  /// from [url], where the page serves [asset]. Empty when the style names no
  /// family.
  String fontFace(String url) => switch (_family) {
    final family? =>
      '@font-face{font-family:"$family";'
          'src:url("$url") format("truetype");'
          'font-weight:400;font-style:normal;font-display:swap;}',
    null => '',
  };
}
