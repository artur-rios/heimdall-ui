import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Which set of screenshots a run writes: `--dart-define=SHOTS=<set>`, and
/// `after` when the flag is absent.
const String screenshotSet = String.fromEnvironment(
  'SHOTS',
  defaultValue: 'after',
);

/// Loads the fonts a screenshot needs, so text is drawn with letters and
/// icons with glyphs instead of the test engine's boxes.
///
/// It loads every family of the application's `FontManifest.json` (which
/// brings Material Icons) and Roboto from the Flutter SDK's cache, which the
/// Material text styles fall back to. Call it once, before the first frame.
Future<void> loadScreenshotFonts() async {
  await _loadManifestFonts();
  await _loadRoboto();
}

Future<void> _loadManifestFonts() async {
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;

  for (final entry in manifest) {
    final family = (entry as Map<String, dynamic>)['family'] as String;
    final loader = FontLoader(family);

    for (final font in entry['fonts'] as List<dynamic>) {
      loader.addFont(
        rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
      );
    }

    await loader.load();
  }
}

Future<void> _loadRoboto() async {
  final root =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/sdk/flutter';
  final directory = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  ByteData? regular;

  for (final weight in <String>['Regular', 'Medium', 'Bold']) {
    final file = File('$directory/Roboto-$weight.ttf');

    if (!file.existsSync()) {
      throw StateError('The font ${file.path} is missing.');
    }

    final data = ByteData.sublistView(file.readAsBytesSync());
    if (weight == 'Regular') {
      regular = data;
    }

    loader.addFont(Future<ByteData>.value(data));
  }

  await loader.load();

  // The screens name `monospace` (ids, codes), which the test engine has no
  // face for: Roboto stands in, so those are letters and not boxes.
  final monospace = FontLoader('monospace')
    ..addFont(Future<ByteData>.value(regular));
  await monospace.load();
}

/// Writes what the pumped window shows to
/// `build/screenshots/<set>/<name>_<theme>_<width>.png`, at one pixel per
/// logical pixel. The theme is the one the screen is drawn with, and the width
/// is the window's.
///
/// The window's own render view is the repaint boundary that is captured, so
/// the whole screen is in the image, shell included.
Future<void> capture(WidgetTester tester, String name) async {
  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  // The first Theme in the tree is the application's own.
  final brightness = tester
      .widget<Theme>(find.byType(Theme).first)
      .data
      .brightness;
  final theme = brightness == Brightness.dark ? 'dark' : 'light';
  final file = File(
    'build/screenshots/$screenshotSet/'
    '${name}_${theme}_${size.width.round()}.png',
  );

  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;

  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    file.parent.createSync(recursive: true);
    if (bytes == null) {
      throw StateError('Encoding ${file.path} as a PNG gave no bytes.');
    }

    file.writeAsBytesSync(bytes.buffer.asUint8List());
  });
}
