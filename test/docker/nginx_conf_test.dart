import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// nginx does not inherit `add_header` into a location that declares its own,
/// so every location that serves a page repeats the whole set: the app's
/// fallback (`location /`), the static home page at `/`, the static pricing,
/// About and legal pages, the build's files, and the checkout. A header added to, or changed in, one of
/// them and not the others would leave those pages without it.
void main() {
  final configuration = File('docker/nginx.conf').readAsStringSync();
  final locations = _locations(configuration);
  final blocks = _blocks(configuration);

  const fallback = 'location /';
  const home = 'location = /';
  const homeIndex = 'location = /index.html';
  const staticPages =
      'location ~ ^/(?<heimdall_static_page>pricing|about|legal|terms|'
      'privacy|refunds)/?\$';
  const files = r'location ~ \.[^/]*$';
  const checkout = 'location = /checkout';
  const welcome = r'location ~ ^/welcome/?$';

  test('GivenTheConfiguration_WhenRead_ThenTheFivePageLocationsExist', () {
    // Then
    expect(
      locations.keys,
      containsAll(<String>[fallback, home, staticPages, files, checkout]),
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

  for (final location in <String>[home, staticPages, files, checkout]) {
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

  for (final location in <String>[home, staticPages, files]) {
    test('Given"$location"_WhenRead_ThenItsPolicyIsTheFallbacks', () {
      // Then
      expect(
        locations[location]!['Content-Security-Policy'],
        locations[fallback]!['Content-Security-Policy'],
      );
    });
  }

  test('GivenTheHome_WhenRead_ThenItServesTheDocumentTheScopeChooses', () {
    // Then — the static home page, or the app's shell for a calling
    // application's `/?scope=` hand-off, which the app takes on any route
    expect(
      _directives(blocks[home]!),
      contains(r'try_files $heimdall_home_document =404'),
    );
    final map = RegExp(
      r'map\s+\$arg_scope\s+\$heimdall_home_document\s*\{([^}]*)\}',
    ).firstMatch(configuration);
    expect(map, isNotNull);
    expect(_directives(map!.group(1)!), <String>[
      '"" /static-pages/home.html',
      'default /index.html',
    ]);
  });

  test('GivenIndexHtml_WhenRead_ThenItRedirectsToTheHomeForNow', () {
    // Then — one address for the home page, the query kept; a 302, which a
    // browser does not keep, so the redirect can be changed later
    expect(_directives(blocks[homeIndex]!), <String>[
      r'return 302 /$is_args$args',
    ]);
  });

  test('GivenTheOldWelcomeAddress_WhenRead_ThenItMovedToTheHome', () {
    // Then — the app's welcome screen is gone; the home page has its
    // bands and its form, so a link or bookmark to it lands there, for good
    expect(_directives(blocks[welcome]!), <String>[
      r'return 301 /$is_args$args',
    ]);
  });

  test('GivenAMissingFile_WhenRead_ThenItIsA404NotTheShell', () {
    // Then — /sitemap.xml or /wp-login.php is told there is no such file,
    // instead of being given the app's shell with a 200
    expect(_directives(blocks[files]!), contains(r'try_files $uri =404'));
  });

  test('GivenTheAppsRoutes_WhenRead_ThenNoneNamesAFile', () {
    // Given — the paths the app's router declares
    final router = File('lib/app/router.dart').readAsStringSync();
    final routes = RegExp(r"path: '([^']*)'")
        .allMatches(router)
        .map((match) => match.group(1)!)
        .toList();

    // Then — none would be taken for a file and answered with a 404
    expect(routes, isNotEmpty);
    final file = RegExp(r'\.[^/]*$');
    for (final route in routes) {
      expect(file.hasMatch(route), isFalse, reason: route);
    }
  });

  for (final location in <String>[fallback, checkout]) {
    test('Given"$location"_WhenRead_ThenItServesTheShellAsAFile', () {
      // Then — a last parameter of /index.html would be an internal redirect,
      // which `location = /index.html` would answer with a redirect home
      final tryFiles = _directives(blocks[location]!)
          .singleWhere((directive) => directive.startsWith('try_files '));
      expect(tryFiles, endsWith(' /index.html =404'));
    });
  }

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

/// Each location block's text, keyed by its `location ...` line, without
/// its comment lines.
Map<String, String> _blocks(String configuration) {
  final text = configuration
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join('\n');

  return <String, String>{
    for (final block in RegExp(
      r'(location\s+[^{]+?)\s*\{([^}]*)\}',
    ).allMatches(text))
      block.group(1)!.trim(): block.group(2)!,
  };
}

/// A block's directives, each with its whitespace collapsed and without its
/// semicolon.
List<String> _directives(String block) => block
    .split(';')
    .map((directive) => directive.trim().replaceAll(RegExp(r'\s+'), ' '))
    .where((directive) => directive.isNotEmpty)
    .toList();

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
