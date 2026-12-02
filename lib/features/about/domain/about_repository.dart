import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';

/// What the API says about itself, for the About page.
abstract interface class AboutRepository {
  /// The release version of the running API, as in its CHANGELOG.
  Future<Result<String>> apiVersion();
}

final Provider<AboutRepository> aboutRepositoryProvider =
    Provider<AboutRepository>(
      (ref) => throw UnimplementedError(
        'aboutRepositoryProvider must be overridden',
      ),
    );
