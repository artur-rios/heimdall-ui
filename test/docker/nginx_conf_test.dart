import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// nginx does not inherit `add_header` into a location that declares its own,
/// so every location that serves a page repeats the whole set: the app's
/// fallback (`location /`), the static pricing and legal pages, and the
/// checkout. A header added to, or changed in, one of them and not the others
/// would leave those pages without it.
void main() {
  final configuration = File('docker/nginx.conf').readAsStringSync();
  final locations = _locations(configuration);

  const fallback = 'location /';
  const staticPages =
      'location ~ ^/(?<heimdall_static_page>pricing|legal|terms|privacy|'
      'refunds)/?\$';
  const checkout = 'location = /checkout';

  test('GivenTheConfiguration_WhenRead_ThenTheThreePageLocationsExist', () {
    // Then
    expect(
      locations.keys,
      containsAll(<String>[fallback, staticPages, checkout]),
    );
  });

  test('GivenEveryLocation_WhenRead_ThenNoHeaderIsAddedTwice', () {
    // Then — nginx would send both, and a map of them would keep only one
    for (final MapEntry(key: location, value: lines) in _headerLines(
      configuration,
    ).entries) {
      final names = <String>[for (final (name, _) in lines) name];
      expect(names.toSet(), hasLength(names.length), reason: location);
    }
  });

  for (final location in <String>[staticPages, checkout]) {
    test('Given"$location"_WhenRead_ThenItSendsTheFallbacksHeaders', () {
      // Then — the same headers, and the same values but for the policy
      final ours = locations[location]!;
      final theirs = locations[fallback]!;

      expect(ours.keys.toSet(), theirs.keys.toSet());
      for (final header in theirs.keys) {
        if (header != 'Content-Security-Policy') {
          expect(ours[header], theirs[header], reason: header);
        }
      }
    });
  }

  test('GivenTheStaticPages_WhenRead_ThenTheirPolicyIsTheFallbacks', () {
    // Then
    expect(
      locations[staticPages]!['Content-Security-Policy'],
      locations[fallback]!['Content-Security-Policy'],
    );
  });

  test('GivenTheCheckout_WhenRead_ThenItsPolicyOnlyAddsToTheFallbacks', () {
    // Given
    final fallbackPolicy = _policy(
      locations[fallback]!['Content-Security-Policy']!,
    );
    final checkoutPolicy = _policy(
      locations[checkout]!['Content-Security-Policy']!,
    );

    // Then — every directive, with every source of the fallback's
    expect(checkoutPolicy.keys.toSet(), fallbackPolicy.keys.toSet());
    for (final MapEntry(key: directive, value: sources)
        in fallbackPolicy.entries) {
      expect(
        checkoutPolicy[directive],
        containsAll(sources),
        reason: directive,
      );
    }
  });
}

/// Each location block's `add_header` lines as (name, value) in order, keyed
/// by its `location ...` line. Comment lines are left out first.
Map<String, List<(String, String)>> _headerLines(String configuration) {
  final text = configuration
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join('\n');
  final header = RegExp(r'add_header\s+(\S+)\s+("[^"]*"|\S+)(\s+always)?;');

  return <String, List<(String, String)>>{
    for (final block in RegExp(
      r'(location\s+[^{]+?)\s*\{([^}]*)\}',
    ).allMatches(text))
      block.group(1)!.trim(): <(String, String)>[
        for (final line in header.allMatches(block.group(2)!))
          (line.group(1)!, line.group(2)!),
      ],
  };
}

/// Each location block's `add_header` values, by header name.
Map<String, Map<String, String>> _locations(
  String configuration,
) => <String, Map<String, String>>{
  for (final MapEntry(key: location, value: lines) in _headerLines(
    configuration,
  ).entries)
    location: <String, String>{for (final (name, value) in lines) name: value},
};

/// A Content-Security-Policy value (quoted) as its directives' sources.
Map<String, Set<String>> _policy(String value) => <String, Set<String>>{
  for (final directive
      in value
          .replaceAll('"', '')
          .split(';')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty))
    directive.split(RegExp(r'\s+')).first: directive
        .split(RegExp(r'\s+'))
        .skip(1)
        .toSet(),
};
