import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The payment provider must stay replaceable (ruling 17): its name appears
/// only in its own folder, `lib/features/checkout/<name>/`, in the one file
/// that picks the provider, and in the build settings it reads. A second
/// provider is policed the same way by adding its name here.
const List<String> _providers = <String>['paddle'];

const String _selection = 'lib/features/checkout/checkout_providers.dart';
const String _config = 'lib/core/config/app_config.dart';

/// The only lines of [_config] that may name a provider: its settings and
/// their build-time keys.
bool _isProviderSetting(String line, String provider) {
  final capitalised = provider[0].toUpperCase() + provider.substring(1);
  final key = 'HEIMDALL_${provider.toUpperCase()}_';

  return line.contains('${provider}ClientToken') ||
      line.contains('${provider}Environment') ||
      line.contains('_raw$capitalised') ||
      line.contains(key) ||
      line.trimLeft().startsWith('///') &&
          line.toLowerCase().contains(provider);
}

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  for (final provider in _providers) {
    test(
      'GivenLibSources_WhenScannedFor_${provider}_ThenOnlyItsFolderNamesIt',
      () {
        // Given
        final home = 'lib/features/checkout/$provider/';
        final offenders = <String>[];

        // When
        for (final file in files) {
          final path = file.path.replaceAll(r'\', '/');

          if (path.startsWith(home) || path == _selection) {
            continue;
          }

          final lines = file.readAsLinesSync();

          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];

            if (!line.toLowerCase().contains(provider)) {
              continue;
            }

            if (path == _config && _isProviderSetting(line, provider)) {
              continue;
            }

            offenders.add('$path:${i + 1}: ${line.trim()}');
          }
        }

        // Then
        expect(
          offenders,
          isEmpty,
          reason:
              '"$provider" belongs in $home, $_selection and $_config\'s '
              'settings only',
        );
      },
    );
  }

  test('GivenTheScan_WhenRun_ThenItFoundTheSources', () {
    expect(files.length, greaterThan(100));
  });
}
