import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/about_repository.dart';

/// The API's release version for the About page, or `null` when it could not
/// be read.
///
/// The page shows "unavailable" for that rather than an error: the rest of it
/// (this build's version, the links) does not depend on the API, so a failure
/// here must not hide it. Auto-disposed, so it is read again on each visit and
/// goes with the page.
final FutureProvider<String?> aboutControllerProvider =
    FutureProvider.autoDispose<String?>((ref) async {
      final result = await ref.watch(aboutRepositoryProvider).apiVersion();

      return result.valueOrNull;
    });
