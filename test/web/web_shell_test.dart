import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
    // Given — the design system's checkout, when it sits beside this one
    final dist = Directory('../bifrost/logos/heimdall/dist/web');
    const files = [
      'favicon.svg',
      'favicon.png',
      'favicon-16.png',
      'favicon-48.png',
      'apple-touch-icon.png',
      'icons/Icon-192.png',
      'icons/Icon-512.png',
      'icons/Icon-maskable-192.png',
      'icons/Icon-maskable-512.png',
    ];

    for (final name in files) {
      // Then — every file is there, and is the design system's bytes
      final file = File('web/$name');
      expect(file.existsSync(), isTrue, reason: name);
      final source = File('${dist.path}/$name');
      if (source.existsSync()) {
        expect(file.readAsBytesSync(), source.readAsBytesSync(), reason: name);
      }
    }
  });
}
