import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../domain/application.dart';
import '../domain/application_repository.dart';

/// Which application a detail screen is showing.
///
/// An application is identified by its scope as well as itself, so the family
/// is keyed by both rather than by the identifier alone.
class ApplicationRef {
  const ApplicationRef({required this.scopeId, required this.applicationId});

  final String scopeId;
  final String applicationId;

  @override
  bool operator ==(Object other) =>
      other is ApplicationRef &&
      other.scopeId == scopeId &&
      other.applicationId == applicationId;

  @override
  int get hashCode => Object.hash(scopeId, applicationId);
}

/// How far the application detail has got.
sealed class ApplicationDetailState {
  const ApplicationDetailState();
}

/// The record is being read.
final class ApplicationDetailLoading extends ApplicationDetailState {
  const ApplicationDetailLoading();
}

/// AF-22a and AF-22b — the record could not be read.
final class ApplicationDetailUnavailable extends ApplicationDetailState {
  const ApplicationDetailUnavailable(this.failure);

  final Failure failure;

  bool get isNotFound => failure.kind == FailureKind.notFound;
  bool get isForbidden => failure.kind == FailureKind.forbidden;
}

/// The application is gone, and the screen returns to the listing.
final class ApplicationDeleted extends ApplicationDetailState {
  const ApplicationDeleted();
}

/// The record is on screen.
final class ApplicationDetailLoaded extends ApplicationDetailState {
  const ApplicationDetailLoaded(
    this.application, {
    this.saving = false,
    this.saveFailure,
    this.saved = false,
    this.deleting = false,
    this.deleteFailure,
    this.settingPermission = false,
    this.permissionFailure,
  });

  final Application application;
  final bool saving;
  final Failure? saveFailure;
  final bool saved;

  /// A deletion is on its way. Both controls are disabled while it is.
  final bool deleting;

  /// AF-23b — the API refused to delete, and the application stays open.
  final Failure? deleteFailure;

  /// AF-22d — a logically deleted application is shown, but nothing about it
  /// may be changed from here.
  /// UC-83 — a change of the invitation permission is on its way.
  final bool settingPermission;

  /// UC-83 — the API refused the last change of the invitation permission.
  final Failure? permissionFailure;

  /// Any request this screen sends is on its way.
  bool get busy => saving || deleting || settingPermission;

  bool get isReadOnly => application.isDeleted;

  ApplicationDetailLoaded copyWith({
    Application? application,
    bool? saving,
    Failure? saveFailure,
    bool clearSaveFailure = false,
    bool? saved,
    bool? deleting,
    Failure? deleteFailure,
    bool clearDeleteFailure = false,
    bool? settingPermission,
    Failure? permissionFailure,
    bool clearPermissionFailure = false,
  }) => ApplicationDetailLoaded(
    application ?? this.application,
    saving: saving ?? this.saving,
    saveFailure: clearSaveFailure ? null : (saveFailure ?? this.saveFailure),
    saved: saved ?? this.saved,
    deleting: deleting ?? this.deleting,
    deleteFailure: clearDeleteFailure
        ? null
        : (deleteFailure ?? this.deleteFailure),
    settingPermission: settingPermission ?? this.settingPermission,
    permissionFailure: clearPermissionFailure
        ? null
        : (permissionFailure ?? this.permissionFailure),
  );
}

final NotifierProviderFamily<
  ApplicationDetailController,
  ApplicationDetailState,
  ApplicationRef
>
applicationDetailControllerProvider =
    NotifierProvider.family<
      ApplicationDetailController,
      ApplicationDetailState,
      ApplicationRef
    >(ApplicationDetailController.new);

/// Owns one application's detail: reading it, and saving edits to it.
class ApplicationDetailController extends Notifier<ApplicationDetailState>
    with BuildEpoch<ApplicationDetailState> {
  ApplicationDetailController(this.arg);

  /// The family argument this controller was created for.
  final ApplicationRef arg;

  @override
  ApplicationDetailState build() {
    startEpoch();

    return const ApplicationDetailLoading();
  }

  Future<void> load() async {
    // A save or delete in flight owns the state: loading over it would drop
    // its `saving`/`deleting` guard and let its answer overwrite the reread.
    final current = state;

    if (current is ApplicationDetailLoaded && current.busy) {
      return;
    }

    state = const ApplicationDetailLoading();

    final epoch = this.epoch;
    final result = await ref
        .read(applicationRepositoryProvider)
        .getById(scopeId: arg.scopeId, id: arg.applicationId);

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: ApplicationDetailLoaded.new,
      onFailure: ApplicationDetailUnavailable.new,
    );
  }

  /// Saves [name] and [ownerId].
  ///
  /// AF-22e is enforced by the screen, which keeps the control disabled until
  /// something differs; the same comparison is repeated here so a submission
  /// from the keyboard obeys it too.
  Future<void> save({required String name, required String ownerId}) async {
    final current = state;

    if (current is! ApplicationDetailLoaded ||
        current.busy ||
        current.isReadOnly) {
      return;
    }

    if (name == current.application.name &&
        ownerId == current.application.ownerId) {
      return;
    }

    state = current.copyWith(
      saving: true,
      clearSaveFailure: true,
      saved: false,
    );

    final epoch = this.epoch;
    final result = await ref
        .read(applicationRepositoryProvider)
        .update(
          scopeId: arg.scopeId,
          id: arg.applicationId,
          name: name,
          ownerId: ownerId,
        );

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      // The update's answer carries no invitation permission (UC-18's output),
      // and a rename does not change it, so the one on screen is kept.
      onSuccess: (application) => ApplicationDetailLoaded(
        application.withInvitationPermission(
          current.application.canSendRegistrationInvitations,
        ),
        saved: true,
      ),
      // AF-22c: the refusal is kept as it came back, and the record on screen
      // is still the one the API last confirmed.
      onFailure: (failure) =>
          current.copyWith(saving: false, saveFailure: failure),
    );
  }

  /// Drops the "saved" acknowledgement and any refused save, so a later edit
  /// starts clean.
  void acknowledgeSave() {
    if (state case final ApplicationDetailLoaded loaded) {
      state = loaded.copyWith(saved: false, clearSaveFailure: true);
    }
  }

  /// Logically deletes the application. The record is hidden, not erased.
  /// The API has no restore: only an operator can undo it, in the
  /// database, within the retention window. The confirmation says so
  /// before this is called.
  /// UC-83 — allows or stops the application sending its scope's
  /// registration invitations with its own token.
  Future<void> setInvitationPermission({required bool enabled}) async {
    final current = state;

    if (current is! ApplicationDetailLoaded ||
        current.busy ||
        current.isReadOnly ||
        current.application.canSendRegistrationInvitations == enabled) {
      return;
    }

    state = current.copyWith(
      settingPermission: true,
      clearPermissionFailure: true,
    );

    final epoch = this.epoch;
    final result = await ref
        .read(applicationRepositoryProvider)
        .setInvitationPermission(
          scopeId: arg.scopeId,
          id: arg.applicationId,
          enabled: enabled,
        );

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: (allowed) => current.copyWith(
        application: current.application.withInvitationPermission(allowed),
        settingPermission: false,
      ),
      // AF-83b to AF-83d: the switch stays where the API last confirmed it.
      onFailure: (failure) => current.copyWith(
        settingPermission: false,
        permissionFailure: failure,
      ),
    );
  }

  Future<void> delete() => _delete(
    (repository) =>
        repository.delete(scopeId: arg.scopeId, id: arg.applicationId),
  );

  /// Permanently deletes the application.
  Future<void> deletePermanently() => _delete(
    (repository) =>
        repository.hardDelete(scopeId: arg.scopeId, id: arg.applicationId),
  );

  Future<void> _delete(
    Future<Result<void>> Function(ApplicationRepository repository) send,
  ) async {
    final current = state;

    // One request at a time: each settles on the state it started from.
    if (current is! ApplicationDetailLoaded || current.busy) {
      return;
    }

    state = current.copyWith(deleting: true, clearDeleteFailure: true);

    final epoch = this.epoch;
    final result = await send(ref.read(applicationRepositoryProvider));

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    switch (result) {
      case Success<void>():
        ref.markHomeDataStale();
        state = const ApplicationDeleted();
      case FailureResult<void>(:final failure):
        // Somebody already deleted it, which is the outcome that was asked
        // for.
        state = failure.kind == FailureKind.notFound
            ? const ApplicationDeleted()
            : current.copyWith(deleting: false, deleteFailure: failure);
    }
  }
}
