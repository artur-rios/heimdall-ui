import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../scopes/presentation/scope_detail_controller.dart';
import '../domain/registration_invitation.dart';
import '../domain/registration_invitation_repository.dart';
import 'invitation_list_controller.dart';
import 'system_settings_controller.dart';

/// How far UI-42's send has got.
class SendInvitationsState {
  const SendInvitationsState({
    this.sending = false,
    this.results,
    this.failure,
    this.paused = false,
  });

  /// A send is on its way; none other may start.
  final bool sending;

  /// What became of each address of the last send, in the order sent.
  final List<InvitationSendResult>? results;

  /// What the API said to a send it refused: a `409` when the target's mode
  /// takes no invitations (AF-42e), a `429` (AF-42f). Nothing was sent.
  final Failure? failure;

  /// A `429` asked to wait (FR-UX-09): no send starts until the wait, held
  /// to a day, is over. [failure] says how long meanwhile.
  final bool paused;
}

final NotifierProviderFamily<
  SendInvitationsController,
  SendInvitationsState,
  InvitationTarget
>
sendInvitationsControllerProvider =
    NotifierProvider.family<
      SendInvitationsController,
      SendInvitationsState,
      InvitationTarget
    >(SendInvitationsController.new);

/// UI-42 — sends one target's invitations, a scope's or Heimdall's. The
/// family argument is the target.
class SendInvitationsController extends Notifier<SendInvitationsState>
    with BuildEpoch<SendInvitationsState> {
  SendInvitationsController(this.arg);

  final InvitationTarget arg;

  /// Ends a `429`'s pause once the wait the API asked for is over.
  Timer? _pause;

  @override
  SendInvitationsState build() {
    startEpoch();
    ref.onDispose(() {
      _pause?.cancel();
      _pause = null;
    });

    return const SendInvitationsState();
  }

  /// Invites [emails], already parsed and counted by the form, for
  /// [lifetime]. Once one is sent the list reads its first page again, where
  /// it shows. A `409` means the mode changed meanwhile, so the mode is read
  /// again and the form says why it is off. A `429` with a wait pauses
  /// sending for it (FR-UX-09). A call while one is in flight, or paused,
  /// sends nothing.
  ///
  /// A Heimdall invitation names its [kind]; a customer one may grant
  /// [complimentaryPlan] free until [complimentaryUntil] (FR-RI-25).
  Future<void> send({
    required List<String> emails,
    required Duration lifetime,
    InvitationKind? kind,
    String? complimentaryPlan,
    DateTime? complimentaryUntil,
  }) async {
    if (state.sending || state.paused) {
      return;
    }

    state = const SendInvitationsState(sending: true);

    final epoch = this.epoch;
    final result = await ref
        .read(registrationInvitationRepositoryProvider)
        .send(
          arg,
          emails: emails,
          lifetime: lifetime,
          kind: kind,
          complimentaryPlan: complimentaryPlan,
          complimentaryUntil: complimentaryUntil,
        );

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: (results) => SendInvitationsState(results: results),
      onFailure: (failure) => SendInvitationsState(failure: failure),
    );

    // Held to a day, never zero or less (Failure.pause).
    if (result.failureOrNull?.pause case final Duration wait) {
      _pauseSending(wait);
    }

    switch (result) {
      case Success(:final value)
          when value.any((r) => r.outcome == InvitationSendOutcome.sent):
        await ref.read(invitationListControllerProvider(arg).notifier).reload();
      case FailureResult(:final failure)
          when failure.kind == FailureKind.conflict:
        await _readModeAgain();
      default:
        break;
    }
  }

  /// Drops the last send's outcome, so a screen opened again starts clean.
  /// A send in flight keeps its place, and its answer still shows; a pause
  /// keeps it too, with the refusal that says how long.
  void clear() {
    if (state.sending || state.paused) {
      return;
    }

    state = const SendInvitationsState();
  }

  void _pauseSending(Duration wait) {
    _pause?.cancel();
    state = SendInvitationsState(failure: state.failure, paused: true);
    _pause = Timer(wait, () {
      _pause = null;
      state = SendInvitationsState(
        results: state.results,
        failure: state.failure,
      );
    });
  }

  Future<void> _readModeAgain() => switch (arg) {
    ScopeTarget(:final scopeId) =>
      ref.read(scopeDetailControllerProvider(scopeId).notifier).refresh(),
    HeimdallTarget() =>
      ref.read(systemSettingsControllerProvider.notifier).load(),
  };
}
