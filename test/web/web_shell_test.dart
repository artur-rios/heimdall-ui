import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/icon_fingerprints.dart';

/// The web shell (`web/index.html`) and its manifest. The image serves a
/// static home page at `/`, so nothing that means to open the app may point
/// there, and the shell's own metadata describes Heimdall, not its stack.
void main() {
  final shell = File('web/index.html').readAsStringSync();
  final manifest = jsonDecode(
    File('web/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  String description() =>
      RegExp(r'<meta name="description" content="([^"]*)">')
          .firstMatch(shell)!
          .group(1)!;

  test('GivenTheManifest_WhenRead_ThenTheInstalledAppStartsAtSignIn', () {
    // Then — `/` is the static home page; `/login` takes a signed-in person
    // home and asks anyone else to sign in
    expect(manifest['start_url'], '/login');
  });

  test('GivenTheManifest_WhenRead_ThenItsIdIsTheOldStartAddress', () {
    // Then — without an id an app is known by its start address, which was
    // `.`, the root: an installed app keeps its identity only with this one
    expect(manifest['id'], '/');
  });

  test('GivenTheShell_WhenRead_ThenItsDescriptionSaysWhatHeimdallIs', () {
    // Then
    expect(description(), isNot(contains('Flutter')));
    expect(description(), contains('Heimdall'));
    expect(description().length, greaterThan(50));
  });

  test('GivenTheManifest_WhenRead_ThenItsDescriptionIsTheShells', () {
    // Then
    expect(manifest['description'], description());
  });

  test('GivenTheManifest_WhenRead_ThenItsColoursAreTheLogoTile', () {
    // Then
    expect(manifest['background_color'], '#0a0a0a');
    expect(manifest['theme_color'], '#0a0a0a');
  });

  test('GivenTheShell_WhenRead_ThenItNamesAThemeColourForEachScheme', () {
    // Then
    expect(
      shell,
      contains(
        '<meta name="theme-color" content="#ffffff" '
        'media="(prefers-color-scheme: light)">',
      ),
    );
    expect(
      shell,
      contains(
        '<meta name="theme-color" content="#121212" '
        'media="(prefers-color-scheme: dark)">',
      ),
    );
    expect(RegExp('name="theme-color"').allMatches(shell), hasLength(2));
  });

  test('GivenTheShell_WhenRead_ThenTheAppleTouchIconIsItsOwnFile', () {
    // Then
    expect(
      shell,
      contains('rel="apple-touch-icon" href="apple-touch-icon.png"'),
    );
    expect(File('web/apple-touch-icon.png').existsSync(), isTrue);
  });

  test('GivenTheIconFiles_WhenRead_ThenNoneIsFluttersPlaceholder', () {
    // Given — the pinned set (test/support/icon_fingerprints.dart)
    final web = iconFingerprints.entries.where((e) => e.key.startsWith('web/'));
    final dist = Directory('../bifrost/logos/heimdall/dist/web');

    for (final entry in web) {
      // Then — every web file is the logo's bytes
      final file = File(entry.key);
      expect(file.existsSync(), isTrue, reason: entry.key);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, entry.value.length, reason: entry.key);
      expect(fingerprint(bytes), entry.value.fnv, reason: entry.key);

      // And, when the design system's checkout sits beside this one, its own
      final source = File('${dist.path}/${entry.key.substring('web/'.length)}');
      if (source.existsSync()) {
        expect(bytes, source.readAsBytesSync(), reason: entry.key);
      }
    }
  });

  test('GivenTheManifest_WhenRead_ThenEachIconIsAFileOfTheSizeItStates', () {
    // Then
    final icons = (manifest['icons'] as List).cast<Map<String, dynamic>>();
    expect(icons, isNotEmpty);
    for (final icon in icons) {
      final file = File('web/${icon['src']}');
      expect(file.existsSync(), isTrue, reason: '${icon['src']}');
      final (width, height) = pngSize(file.readAsBytesSync());
      expect(icon['sizes'], '${width}x$height', reason: '${icon['src']}');
    }
  });
}
