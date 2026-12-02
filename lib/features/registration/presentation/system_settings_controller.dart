import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../domain/registration_mode.dart';
import '../domain/system_settings_repository.dart';

/// How far UI-41's Heimdall settings have got.
sealed class SystemSettingsState {
  const SystemSettingsState();
}

/// The mode is being read.
final class SystemSettingsLoading extends SystemSettingsState {
  const SystemSettingsLoading();
}

/// The mode could not be read.
final class SystemSettingsUnavailable extends SystemSettingsState {
  const SystemSettingsUnavailable(this.failure);

  final Failure failure;
}

/// Heimdall's sign-up mode is on screen.
final class SystemSettingsLoaded extends SystemSettingsState {
  const SystemSettingsLoaded(this.mode, {this.isBusy = false, this.failure});

  /// The mode the API last confirmed.
  final RegistrationMode mode;

  /// A write is on its way; none other may start.
  final bool isBusy;

  /// The API refused the last change.
  final Failure? failure;
}

final NotifierProvider<SystemSettingsController, SystemSettingsState>
systemSettingsControllerProvider =
    NotifierProvider<SystemSettingsController, SystemSettingsState>(
      SystemSettingsController.new,
    );

/// UI-41 — how administrators sign up to Heimdall itself (FR-RG-07).
class SystemSettingsController extends Notifier<SystemSettingsState>
    with BuildEpoch<SystemSettingsState> {
  @override
  SystemSettingsState build() {
    startEpoch();

    return const SystemSettingsLoading();
  }

  Future<void> load() async {
    state = const SystemSettingsLoading();

    final epoch = this.epoch;
    final result = await ref
        .read(systemSettingsRepositoryProvider)
        .registrationMode();

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: SystemSettingsLoaded.new,
      onFailure: SystemSettingsUnavailable.new,
    );
  }

  /// Sets the mode; the screen has asked first where it must. A refusal keeps
  /// the mode the API last confirmed, with its message.
  Future<void> setRegistrationMode(RegistrationMode mode) async {
    final current = state;

    if (current is! SystemSettingsLoaded || current.isBusy) {
      return;
    }

    state = SystemSettingsLoaded(current.mode, isBusy: true);

    final epoch = this.epoch;
    final result = await ref
        .read(systemSettingsRepositoryProvider)
        .setRegistrationMode(mode);

    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: SystemSettingsLoaded.new,
      onFailure: (failure) =>
          SystemSettingsLoaded(current.mode, failure: failure),
    );
  }
}
