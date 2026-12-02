import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import 'registration_mode.dart';

/// Heimdall's own settings a System Admin changes (FR-RG-07): for now, how
/// administrators sign up.
abstract interface class SystemSettingsRepository {
  /// Heimdall's registration mode.
  Future<Result<RegistrationMode>> registrationMode();

  /// Sets Heimdall's registration mode, answering it as the API now holds it.
  /// The API accepts only [RegistrationMode.heimdallModes].
  Future<Result<RegistrationMode>> setRegistrationMode(RegistrationMode mode);
}

final Provider<SystemSettingsRepository> systemSettingsRepositoryProvider =
    Provider<SystemSettingsRepository>(
      (ref) => throw UnimplementedError(
        'systemSettingsRepositoryProvider must be overridden',
      ),
    );
