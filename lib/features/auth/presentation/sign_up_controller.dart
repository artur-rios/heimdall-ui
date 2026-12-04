import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../registration/domain/registration_invitation.dart';
import '../domain/auth_repository.dart';
import 'session_controller.dart';
import 'sign_up_form.dart';

/// Where a sign-up by invitation creates the account: in a scope (UI-43), or
/// in Heimdall itself, as a System Admin (UI-44).
///
/// Compared by value, so two targets naming the same scope key the same
/// provider family entry.
sealed class SignUpTarget {
  const SignUpTarget();

  /// A User of the scope [scopeId].
  const factory SignUpTarget.scope(String scopeId) = ScopeSignUpTarget;

  /// A System Admin of Heimdall.
  static const SignUpTarget heimdall = HeimdallSignUpTarget();

  /// A customer of Heimdall: a Scope Admin with a customer account (UC-74).
  static const SignUpTarget customer = CustomerSignUpTarget();

  /// The scope the API is asked about, or `null` for Heimdall.
  String? get scopeId;
}

/// A sign-up to the scope [scopeId].
final class ScopeSignUpTarget extends SignUpTarget {
  const ScopeSignUpTarget(this.scopeId);

  @override
  final String scopeId;

  @override
  bool operator ==(Object other) =>
      other is ScopeSignUpTarget && other.scopeId == scopeId;

  @override
  int get hashCode => Object.hash(ScopeSignUpTarget, scopeId);

  @override
  String toString() => 'SignUpTarget.scope($scopeId)';
}

/// A sign-up to Heimdall, which creates a System Admin.
final class HeimdallSignUpTarget extends SignUpTarget {
  const HeimdallSignUpTarget();

  @override
  String? get scopeId => null;

  @override
  bool operator ==(Object other) => other is HeimdallSignUpTarget;

  @override
  int get hashCode => (HeimdallSignUpTarget).hashCode;

  @override
  String toString() => 'SignUpTarget.heimdall';
}

/// A sign-up to Heimdall with a customer code, which creates a Scope Admin
/// and their customer account. Heimdall's mode decides, as for a System Admin.
final class CustomerSignUpTarget extends SignUpTarget {
  const CustomerSignUpTarget();

  @override
  String? get scopeId => null;

  @override
  bool operator ==(Object other) => other is CustomerSignUpTarget;

  @override
  int get hashCode => (CustomerSignUpTarget).hashCode;

  @override
  String toString() => 'SignUpTarget.customer';
}

/// Whether the target takes sign-ups by invitation, as far as is known.
enum SignUpAvailability {
  /// Its registration mode is being read.
  checking,

  /// Its mode accepts invitations: the form is offered.
  open,

  /// Its mode takes no invitations (AF-43a, AF-44a): no form.
  unavailable,

  /// Its mode could not be read; the reason is in
  /// [SignUpState.modeFailure].
  unreadable,
}

/// How far a sign-up by invitation has got.
class SignUpState {
  const SignUpState({
    this.availability = SignUpAvailability.checking,
    this.modeFailure,
    this.submitting = false,
    this.failure,
    this.created = false,
  });

  final SignUpAvailability availability;

  /// Why the mode could not be read, while [availability] is
  /// [SignUpAvailability.unreadable].
  final Failure? modeFailure;

  /// A registration is on its way; no other may start.
  final bool submitting;

  /// What the API said to the last registration it refused, or why it could
  /// not be reached.
  final Failure? failure;

  /// The account exists. The page leaves for the sign-in screen.
  final bool created;
}

final NotifierProviderFamily<SignUpController, SignUpState, SignUpTarget>
signUpControllerProvider =
    NotifierProvider.family<SignUpController, SignUpState, SignUpTarget>(
      SignUpController.new,
    );

/// UI-43, UI-44 — one sign-up by invitation, from reading whether the target
/// takes one to the account being created. The family argument is the
/// target.
class SignUpController extends Notifier<SignUpState>
    with BuildEpoch<SignUpState> {
  SignUpController(this.arg);

  final SignUpTarget arg;

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  SignUpState build() {
    startEpoch();

    return const SignUpState();
  }

  /// Starts the page afresh and reads the target's registration mode: the
  /// form is offered only when it accepts invitations. Whatever an earlier
  /// visit left — a refusal, a success, an answer still on its way — is
  /// dropped.
  Future<void> open() async {
    advanceEpoch();
    state = const SignUpState();

    final epoch = this.epoch;
    final result = await guardUnexpected(
      () => _repository.registrationMode(scopeId: arg.scopeId),
    );

    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: (mode) => SignUpState(
        availability: mode.acceptsInvitations
            ? SignUpAvailability.open
            : SignUpAvailability.unavailable,
      ),
      onFailure: (failure) => SignUpState(
        availability: SignUpAvailability.unreadable,
        modeFailure: failure,
      ),
    );
  }

  /// Asks whether [code] would be accepted by the target (FR-RG-12). The code
  /// goes as typed, only trimmed: the API ignores case, hyphens and spaces.
  /// `null` when the API could not say, which tells the person nothing either
  /// way.
  Future<InvitationCodeCheck?> checkCode(String code) async {
    final result = await guardUnexpected(
      () => _repository.checkInvitationCode(
        code: code.trim(),
        scopeId: arg.scopeId,
        // Only a customer code admits a customer (FR-BI-03); the others ask
        // as before.
        kind: arg is CustomerSignUpTarget ? InvitationKind.customer : null,
      ),
    );

    return result.valueOrNull;
  }

  /// Creates the account [input] describes. A call while one is in flight,
  /// or once the account exists, sends nothing (FR-RG-11). On success the
  /// sign-in screen is told the account is ready (FR-RG-14).
  Future<void> submit(SignUpInput input) async {
    if (state.submitting || state.created) {
      return;
    }

    final availability = state.availability;
    state = SignUpState(availability: availability, submitting: true);

    final epoch = this.epoch;
    final result = await guardUnexpected(
      () => switch (arg) {
        ScopeSignUpTarget(:final scopeId) => _repository.register(
          name: input.name,
          email: input.email,
          password: input.password,
          scopeId: scopeId,
          invitationCode: input.invitationCode,
        ),
        HeimdallSignUpTarget() => _repository.registerAdmin(
          name: input.name,
          email: input.email,
          password: input.password,
          invitationCode: input.invitationCode,
        ),
        CustomerSignUpTarget() => _repository.registerCustomer(
          name: input.name,
          email: input.email,
          password: input.password,
          invitationCode: input.invitationCode,
        ),
      },
    );

    // Opened again since it was asked: the answer is an earlier visit's.
    if (!isCurrent(epoch)) {
      return;
    }

    switch (result) {
      case Success<void>():
        ref.read(sessionControllerProvider.notifier).noteAccountCreated();
        state = SignUpState(availability: availability, created: true);
      case FailureResult<void>(:final failure):
        state = SignUpState(availability: availability, failure: failure);
    }
  }
}
