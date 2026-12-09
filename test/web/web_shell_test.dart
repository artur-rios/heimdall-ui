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
}
