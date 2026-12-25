import 'dart:io';
import 'dart:ui' as ui;

import 'package:bifrost_ui/testing.dart';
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
/// Bifrost's `loadBifrostFonts` loads every family of the application's
/// `FontManifest.json` (Geist, JetBrains Mono and Material Icons), and Roboto
/// comes from the Flutter SDK's cache, which text styles that name no family
/// fall back to. Call it once, before the first frame.
Future<void> loadScreenshotFonts() async {
  await loadBifrostFonts();
  await _loadRoboto();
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

  // Kept for any text that still names `monospace`, which the test engine
  // has no face for: Roboto stands in, so it is letters and not boxes.
  if (regular == null) {
    throw StateError('The font $directory/Roboto-Regular.ttf was not read.');
  }

  final monospace = FontLoader('monospace')
    ..addFont(Future<ByteData>.value(regular));
  await monospace.load();
}

/// Gives the images on screen (the sidebar's brand mark) the real time they
/// need to load and decode, which `pumpAndSettle` does not wait for: each test
/// starts with an empty image cache.
Future<void> _settleImages(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pump();
}

/// Writes what the pumped window shows to
/// `build/screenshots/<set>/<name>_<theme>_<width>.png`, at one pixel per
/// logical pixel. The theme is the one the screen is drawn with, and the width
/// is the window's.
///
/// The window's own render view is the repaint boundary that is captured, so
/// the whole screen is in the image, shell included.
Future<void> capture(WidgetTester tester, String name) async {
  await _settleImages(tester);
  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  // The brightness the application resolved for itself: the Theme the
  // MaterialApp hands down, read from the app's own Navigator (the outermost
  // Theme of the tree is not necessarily the app's).
  final navigator = find.descendant(
    of: find.byType(MaterialApp),
    matching: find.byType(Navigator),
  );
  final brightness = Theme.of(tester.element(navigator.first)).brightness;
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
