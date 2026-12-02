import 'package:heimdall_api_client/api.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/about_repository.dart';

/// [AboutRepository] over the generated client.
class ApiAboutRepository implements AboutRepository {
  const ApiAboutRepository(this._client);

  final AboutClient _client;

  @override
  Future<Result<String>> apiVersion() async {
    try {
      // Not an envelope: the endpoint answers the bare `{ "version": … }`.
      final response = await _client.aboutAbout();
      final version = response.version?.trim();

      if (version == null || version.isEmpty) {
        return const FailureResult<String>(_incompleteResponse);
      }

      return Success<String>(version);
    } catch (error, stackTrace) {
      return FailureResult<String>(failureFromRequest(error, stackTrace));
    }
  }
}

/// A successful answer that nonetheless lacks what the page needs. It should
/// not happen; saying so plainly beats a blank version if it ever does.
const Failure _incompleteResponse = Failure(
  kind: FailureKind.unknown,
  errors: <String>['The API returned an incomplete response.'],
);
