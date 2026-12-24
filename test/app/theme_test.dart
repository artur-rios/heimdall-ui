import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('GivenLightTheme_WhenBuilt_ThenUsesMaterialThreeAndLightBrightness', () {
    // Given / When
    final theme = buildLightTheme();

    // Then
    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.brightness, Brightness.light);
  });

  test('GivenDarkTheme_WhenBuilt_ThenUsesMaterialThreeAndDarkBrightness', () {
    // Given / When
    final theme = buildDarkTheme();

    // Then
    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.brightness, Brightness.dark);
  });

  test('GivenBothThemes_WhenCompared_ThenTheyDifferInTheirSurfaces', () {
    // Given
    final light = buildLightTheme();
    final dark = buildDarkTheme();

    // When
    final differ = light.colorScheme.surface != dark.colorScheme.surface;

    // Then
    expect(differ, isTrue);
  });

  test(
    'GivenLightTheme_WhenBuilt_ThenItsPrimaryIsHeimdallsLightAccent',
    () => expect(
      buildLightTheme().colorScheme.primary,
      BifrostAccents.heimdall.light,
    ),
  );

  test(
    'GivenDarkTheme_WhenBuilt_ThenItsPrimaryIsHeimdallsDarkAccent',
    () => expect(
      buildDarkTheme().colorScheme.primary,
      BifrostAccents.heimdall.dark,
    ),
  );

  test('GivenEitherTheme_WhenBuilt_ThenItCarriesBifrostsColours', () {
    expect(buildLightTheme().extension<BifrostColors>(), isNotNull);
    expect(buildDarkTheme().extension<BifrostColors>(), isNotNull);
  });
}
