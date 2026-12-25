import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/icon_fingerprints.dart';

/// The icons and window titles of the Android, Linux and Windows runners.
/// Those builds need a container (or a release run), so these tests read the
/// files and keep them true on every pull request.
void main() {
  const densities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
  const res = 'android/app/src/main/res';

  test(
    'GivenTheAndroidResources_WhenRead_ThenEveryDensityHasTheThreeLayers',
    () {
      // Then
      for (final density in densities) {
        for (final name in [
          'ic_launcher',
          'ic_launcher_foreground',
          'ic_launcher_monochrome',
        ]) {
          expect(
            File('$res/mipmap-$density/$name.png').existsSync(),
            isTrue,
            reason: '$density $name',
          );
        }
      }
    },
  );

  test(
    'GivenTheAdaptiveIcon_WhenRead_ThenEachLayerNamesAResourceThatExists',
    () {
      // Given
      final xml = File('$res/mipmap-anydpi-v26/ic_launcher.xml')
          .readAsStringSync();
      final background = File('$res/values/ic_launcher_background.xml')
          .readAsStringSync();

      // Then
      expect(xml, contains('<adaptive-icon'));
      expect(xml, contains('</adaptive-icon>'));
      for (final layer in ['background', 'foreground', 'monochrome']) {
        expect(xml, contains('<$layer '), reason: layer);
      }
      expect(xml, contains('android:drawable="@color/ic_launcher_background"'));
      expect(background, contains('name="ic_launcher_background"'));
      expect(
        xml,
        contains('android:drawable="@mipmap/ic_launcher_foreground"'),
      );
      expect(
        xml,
        contains('android:drawable="@mipmap/ic_launcher_monochrome"'),
      );
      expect(xml, isNot(contains('ic_launcher_round')));
      expect(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:icon="@mipmap/ic_launcher"'),
      );
    },
  );

  test(
    'GivenTheLinuxRunner_WhenRead_ThenTheTitleAndTheWindowIconAreHeimdalls',
    () {
      // Given
      final cmake = File('linux/CMakeLists.txt').readAsStringSync();
      final runner = File('linux/runner/my_application.cc').readAsStringSync();

      // Then — the window is named and wears the icon the bundle installs
      expect(
        runner,
        contains('gtk_header_bar_set_title(header_bar, "Heimdall")'),
      );
      expect(runner, contains('gtk_window_set_title(window, "Heimdall")'));
      expect(runner, contains('gtk_window_set_icon_from_file'));
      expect(runner, contains('"data", "app_icon.png"'));
      expect(cmake, contains('runner/resources/app_icon.png'));
      expect(File('linux/runner/resources/app_icon.png').existsSync(), isTrue);
      // And the identity stays
      expect(cmake, contains('set(BINARY_NAME "heimdall_ui")'));
      expect(
        cmake,
        contains('set(APPLICATION_ID "com.arturrios.heimdall_ui")'),
      );
    },
  );

  test(
    'GivenTheWindowsRunner_WhenRead_ThenTheTitleIsHeimdallAndTheIconIsTheLogo',
    () {
      // Then
      expect(
        File('windows/runner/main.cpp').readAsStringSync(),
        contains('window.Create(L"Heimdall", origin, size)'),
      );
      final source = File(
        '../bifrost/logos/heimdall/dist/windows/app_icon.ico',
      );
      if (source.existsSync()) {
        expect(
          File('windows/runner/resources/app_icon.ico').readAsBytesSync(),
          source.readAsBytesSync(),
        );
      }
    },
  );

  test('GivenTheAndroidIcons_WhenRead_ThenEachLayerHasItsDensitysSize', () {
    // Given — legacy icons are 48 dp, adaptive layers 108 dp
    const scale = {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0,
    };

    for (final entry in scale.entries) {
      for (final layer in [
        ('ic_launcher', 48),
        ('ic_launcher_foreground', 108),
        ('ic_launcher_monochrome', 108),
      ]) {
        // Then
        final side = (layer.$2 * entry.value).round();
        final bytes = File('$res/mipmap-${entry.key}/${layer.$1}.png')
            .readAsBytesSync();
        expect(pngSize(bytes), (
          side,
          side,
        ), reason: '${entry.key} ${layer.$1}');
      }
    }
  });

  test('GivenTheIconFiles_WhenRead_ThenEachIsTheLogoNotAPlaceholder', () {
    // Given — the Android, Windows and Linux files of the pinned set
    final others = iconFingerprints.entries.where(
      (e) => !e.key.startsWith('web/'),
    );

    for (final entry in others) {
      // Then
      final file = File(entry.key);
      expect(file.existsSync(), isTrue, reason: entry.key);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, entry.value.length, reason: entry.key);
      expect(fingerprint(bytes), entry.value.fnv, reason: entry.key);
    }
  });
}
