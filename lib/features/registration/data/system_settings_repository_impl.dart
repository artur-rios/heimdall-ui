import 'package:heimdall_api_client/api.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/registration_mode.dart';
import '../domain/system_settings_repository.dart';
import 'registration_mode_wire.dart';

/// [SystemSettingsRepository] over the generated client.
class ApiSystemSettingsRepository implements SystemSettingsRepository {
  const ApiSystemSettingsRepository(this._client);

  final SystemClient _client;

  @override
  Future<Result<RegistrationMode>> registrationMode() async {
    try {
      final response = await _client.systemGetRegistrationMode();

      if (response.success != true) {
        return FailureResult<RegistrationMode>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      final mode = response.data?.mode;

      if (mode == null) {
        return const FailureResult<RegistrationMode>(_incompleteResponse);
      }

      return Success<RegistrationMode>(registrationModeFromWire(mode));
    } catch (error, stackTrace) {
      return FailureResult<RegistrationMode>(
        failureFromRequest(error, stackTrace),
      );
    }
  }

  @override
  Future<Result<RegistrationMode>> setRegistrationMode(
    RegistrationMode mode,
  ) async {
    try {
      final response = await _client.systemSetRegistrationMode(
        body: SetHeimdallRegistrationModeCommand(
          mode: registrationModeToWire(mode),
        ),
      );

      if (response.success != true) {
        return FailureResult<RegistrationMode>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      final answered = response.data?.mode;

      if (answered == null) {
        return const FailureResult<RegistrationMode>(_incompleteResponse);
      }

      return Success<RegistrationMode>(registrationModeFromWire(answered));
    } catch (error, stackTrace) {
      return FailureResult<RegistrationMode>(
        failureFromRequest(error, stackTrace),
      );
    }
  }
}

/// A successful envelope that nonetheless lacks what the flow needs. It should
/// not happen; saying so plainly beats a null dereference if it ever does.
const Failure _incompleteResponse = Failure(
  kind: FailureKind.unknown,
  errors: <String>['The API returned an incomplete response.'],
);
