import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/features/auth/presentation/credential_input_font.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final body = buildLightTheme().textTheme.bodyLarge!;

  test(
    'GivenTheThemesBodyText_WhenReadForTheInputs_ThenItsFamilyComesFirst',
    () {
      // Given / When
      final font = CredentialInputFont.of(body);

      // Then
      // The app's own typeface, then the system's should the file not load.
      expect(body.fontFamily, contains('Geist'));
      expect(
        font.family,
        '"${body.fontFamily}", Roboto, system-ui, -apple-system, '
        '"Segoe UI", sans-serif',
      );
    },
  );

  test(
    'GivenTheThemesBodyText_WhenReadForTheInputs_ThenItsMetricsCarryOver',
    () {
      // Given / When
      final font = CredentialInputFont.of(body);

      // Then
      expect(font.size, '${body.fontSize}px');
      expect(font.lineHeight, '${body.fontSize! * body.height!}px');
      expect(font.weight, '${body.fontWeight!.value}');
      expect(font.letterSpacing, '${body.letterSpacing!}px');
    },
  );

  test('GivenTheThemesBodyText_WhenItsFaceIsDeclared_ThenTheBundledFileIsTheSource', () {
    // Given
    final font = CredentialInputFont.of(body);

    // When
    final rule = font.fontFace('assets/${CredentialInputFont.asset}');

    // Then
    // The body text's weight is the regular face's, so the one file serves.
    expect(body.fontWeight, FontWeight.w400);
    expect(
      CredentialInputFont.asset,
      'packages/bifrost_ui/fonts/Geist-Regular.ttf',
    );
    expect(
      rule,
      '@font-face{font-family:"${body.fontFamily}";'
      'src:url("assets/packages/bifrost_ui/fonts/Geist-Regular.ttf") '
      'format("truetype");font-weight:400;font-style:normal;'
      'font-display:swap;}',
    );
  });

  test('GivenAStyleWithoutAFamilyOrHeight_WhenRead_ThenTheOldDefaultsHold', () {
    // Given / When
    final font = CredentialInputFont.of(const TextStyle());

    // Then
    expect(
      font.family,
      'Roboto, system-ui, -apple-system, "Segoe UI", sans-serif',
    );
    expect(font.size, '16.0px');
    expect(font.lineHeight, '24px');
    expect(font.weight, '400');
    expect(font.letterSpacing, 'normal');
  });
}
