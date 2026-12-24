import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The family the app's typeface is loaded under by [loadRealMetrics].
const String realMetricsFamily = 'HeimdallRealMetrics';

Future<void>? _loading;

/// Loads the app's typeface, Geist, under [realMetricsFamily] only, so that a
/// test can measure text as the app draws it.
///
/// It is not loaded under its own family name on purpose: the suite runs in
/// bundles that share an isolate (`tool/test_bundles.dart`), and a font the
/// engine has once loaded cannot be taken back. Under its own name it would
/// change the metrics of every test that runs after this one. Safe to call
/// more than once.
Future<void> loadRealMetrics() => _loading ??= _load();

Future<void> _load() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  final assets = <String>[
    for (final entry in manifest.cast<Map<String, Object?>>())
      if ((entry['family']! as String).endsWith('/Geist') ||
          entry['family'] == 'Geist')
        for (final font
            in (entry['fonts']! as List<Object?>).cast<Map<String, Object?>>())
          font['asset']! as String,
  ];

  if (assets.isEmpty) {
    throw StateError('No Geist family in FontManifest.json.');
  }

  // A style of the theme names its family with the package's prefix, which
  // `copyWith` keeps, so the alias is registered under both spellings.
  for (final family in <String>[
    realMetricsFamily,
    'packages/bifrost_ui/$realMetricsFamily',
  ]) {
    final loader = FontLoader(family);
    for (final asset in assets) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

/// [style] in the app's typeface as [loadRealMetrics] loaded it.
TextStyle withRealMetrics(TextStyle style) =>
    style.copyWith(fontFamily: realMetricsFamily, fontFamilyFallback: null);
