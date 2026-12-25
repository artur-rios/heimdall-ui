import 'dart:io';

/// The icon set of every platform, pinned by size and fingerprint, so a test
/// that needs nothing outside this repository can tell the logo from Flutter's
/// placeholder (or from any other file put in its place).
///
/// The files come from the design system, Bifrost's `logos/heimdall/dist`, and
/// are copied byte for byte. When the logo is regenerated and the new files
/// copied here, refresh [iconFingerprints] (between the markers below) with,
/// from the repository's root:
///
///     dart run test/support/icon_fingerprints.dart --write
///
/// Without `--write` it prints the table instead of rewriting this file.
void main(List<String> arguments) {
  final lines = StringBuffer();
  for (final path in iconPaths()) {
    final bytes = File(path).readAsBytesSync();
    lines.writeln(
      "  '$path': (length: ${bytes.length}, fnv: '${fingerprint(bytes)}'),",
    );
  }
  if (!arguments.contains('--write')) {
    stdout.write(lines);
    return;
  }
  final file = File('test/support/icon_fingerprints.dart');
  final source = file.readAsStringSync();
  const begin = '// BEGIN TABLE\n';
  const end = '  // END TABLE';
  final start = source.lastIndexOf(begin);
  final stop = source.lastIndexOf(end);
  file.writeAsStringSync(
    '${source.substring(0, start + begin.length)}$lines${source.substring(stop)}',
  );
}

/// Every file of the set, as a path from the repository's root.
List<String> iconPaths() => [
  for (final name in [
    'favicon.svg',
    'favicon.png',
    'favicon-16.png',
    'favicon-48.png',
    'apple-touch-icon.png',
    'icons/Icon-192.png',
    'icons/Icon-512.png',
    'icons/Icon-maskable-192.png',
    'icons/Icon-maskable-512.png',
  ])
    'web/$name',
  for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'])
    for (final layer in [
      'ic_launcher',
      'ic_launcher_foreground',
      'ic_launcher_monochrome',
    ])
      'android/app/src/main/res/mipmap-$density/$layer.png',
  'windows/runner/resources/app_icon.ico',
  'linux/runner/resources/app_icon.png',
];

/// 64-bit FNV-1a of [bytes], as 16 hex digits.
String fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '${half(hash >>> 32)}${half(hash)}';
}

/// The width and height a PNG's header (IHDR) declares.
(int, int) pngSize(List<int> bytes) {
  int word(int at) =>
      bytes[at] << 24 |
      bytes[at + 1] << 16 |
      bytes[at + 2] << 8 |
      bytes[at + 3];
  return (word(16), word(20));
}

/// Path to the file's length and [fingerprint].
final iconFingerprints = <String, ({int length, String fnv})>{
  // BEGIN TABLE
  'web/favicon.svg': (length: 378, fnv: '24603de9668cc167'),
  'web/favicon.png': (length: 931, fnv: 'ced07e4b55b6a2c7'),
  'web/favicon-16.png': (length: 487, fnv: 'a04cfb9c6a6c37ad'),
  'web/favicon-48.png': (length: 1312, fnv: '5707938db2cba985'),
  'web/apple-touch-icon.png': (length: 3138, fnv: '247598b8d4c24d92'),
  'web/icons/Icon-192.png': (length: 4567, fnv: '8fdd6bd118ed0865'),
  'web/icons/Icon-512.png': (length: 12630, fnv: 'afce81e15ad646f2'),
  'web/icons/Icon-maskable-192.png': (length: 2875, fnv: '563405b4c749b1ce'),
  'web/icons/Icon-maskable-512.png': (length: 8035, fnv: '87e369a93d2b6600'),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': (
    length: 1312,
    fnv: '5707938db2cba985',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png': (
    length: 1490,
    fnv: '4a62769bf65beb78',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_monochrome.png': (
    length: 1364,
    fnv: '0f07825f4702534a',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': (
    length: 1859,
    fnv: '48a2d29a3b0b0fea',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png': (
    length: 2347,
    fnv: '6302933406ee6ebf',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_monochrome.png': (
    length: 2184,
    fnv: '3ddfdb2c589afb9a',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': (
    length: 2342,
    fnv: 'b38e7c05f5ad5aa5',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png': (
    length: 3062,
    fnv: '0c2c0b62ab015a31',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_monochrome.png': (
    length: 2908,
    fnv: 'ca2d64a64c49970e',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': (
    length: 3566,
    fnv: '119f568e8ce764dc',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png': (
    length: 4622,
    fnv: 'c873af7081ab5b79',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_monochrome.png': (
    length: 4428,
    fnv: '07ca7ba1853e7d11',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': (
    length: 4567,
    fnv: '8fdd6bd118ed0865',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png': (
    length: 5978,
    fnv: '10cd57802183cea4',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_monochrome.png': (
    length: 6097,
    fnv: '471feead10b50988',
  ),
  'windows/runner/resources/app_icon.ico': (
    length: 49168,
    fnv: '1d6594ab8c4cf4bd',
  ),
  'linux/runner/resources/app_icon.png': (
    length: 6146,
    fnv: 'd1d4539984725b7d',
  ),
  // END TABLE
};
