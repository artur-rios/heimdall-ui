import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../home/presentation/dashboard_controller.dart';
import '../../registration/domain/registration_mode.dart';
import '../domain/email_link.dart';
import '../domain/scope.dart';
import '../domain/scope_repository.dart';
import 'scope_list_controller.dart';

/// Which of the screen's three writes is outstanding: UI-31's Google Sign-In
/// and email links, and UI-41's registration mode.
enum SignInSettingsAction { googleSignIn, registrationMode, emailLinks }

/// How far UI-31's screen has got.
sealed class SignInSettingsState {
  const SignInSettingsState();
}

/// The scope is being read.
final class SignInSettingsLoading extends SignInSettingsState {
  const SignInSettingsLoading();
}

/// AF-31a and AF-31h — the scope could not be read.
final class SignInSettingsUnavailable extends SignInSettingsState {
  const SignInSettingsUnavailable(this.failure);

  final Failure failure;

  bool get isNotFound => failure.kind == FailureKind.notFound;
  bool get isForbidden => failure.kind == FailureKind.forbidden;
}

/// The scope's settings are on screen.
final class SignInSettingsLoaded extends SignInSettingsState {
  const SignInSettingsLoaded(
    this.scope, {
    this.inFlight,
    this.googleSignInFailure,
    this.registrationModeFailure,
    this.linksFailure,
    this.linksSaved = false,
  });

  final Scope scope;

  /// The write on its way, if any. One at a time: each settles on the state
  /// it started from, so a second in flight would be overwritten by whichever
  /// answered last.
  final SignInSettingsAction? inFlight;

  /// AF-15a / AF-31c — the API refused the Google Sign-In toggle.
  final Failure? googleSignInFailure;

  /// AF-41c / AF-41e — the API refused the registration mode.
  final Failure? registrationModeFailure;

  /// AF-31d — the API refused the links.
  final Failure? linksFailure;

  /// The links were saved; the card shows the saved notice.
  final bool linksSaved;

  bool get isBusy => inFlight != null;

  /// AF-31b — a logically deleted scope is shown, and nothing changes it.
  bool get isReadOnly => scope.isDeleted;
}

final NotifierProviderFamily<
  ScopeSignInSettingsController,
  SignInSettingsState,
  String
>
scopeSignInSettingsControllerProvider =
    NotifierProvider.family<
      ScopeSignInSettingsController,
      SignInSettingsState,
      String
    >(ScopeSignInSettingsController.new);

/// UI-31 and UI-41 — one scope's ways in: Google Sign-In, its registration
/// mode, and the links its emails point at.
class ScopeSignInSettingsController extends Notifier<SignInSettingsState>
    with BuildEpoch<SignInSettingsState> {
  ScopeSignInSettingsController(this.arg);

  /// The scope's identifier.
  final String arg;

  @override
  SignInSettingsState build() {
    startEpoch();

    return const SignInSettingsLoading();
  }

  Future<void> load() async {
    state = const SignInSettingsLoading();

    final epoch = this.epoch;
    final result = await ref.read(scopeRepositoryProvider).getById(arg);

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: SignInSettingsLoaded.new,
      onFailure: SignInSettingsUnavailable.new,
    );
  }

  /// UI-15, now on this screen. The toggle's output carries no privacy
  /// settings, so they are kept from the scope already known rather than read
  /// as cleared. It does carry self-registration and the registration mode,
  /// but an API older than the registration modes leaves them out, which would
  /// read as Closed; the toggle changes neither, so they are kept from the
  /// known scope too.
  Future<void> setGoogleSignIn(bool enabled) => _write(
    SignInSettingsAction.googleSignIn,
    (repository) => repository.setGoogleSignIn(id: arg, enabled: enabled),
    merge: (answer, known) =>
        answer.withPrivacySettingsOf(known).withSelfRegistrationOf(known),
  );

  /// UI-41 — sets how people join the scope (FR-RG-04). The screen asks
  /// first when the change takes something away, or opens self-registration
  /// with no verification link; by the time this runs the person has agreed. The
  /// answer is the confirmed mode, merged with the privacy settings already
  /// known.
  Future<void> setRegistrationMode(RegistrationMode mode) => _write(
    SignInSettingsAction.registrationMode,
    (repository) => repository.setRegistrationMode(id: arg, mode: mode),
    merge: (answer, known) => answer.withPrivacySettingsOf(known),
  );

  /// Saves the three links, trimmed, with an empty one as `null` (a clear).
  /// The API treats the body as the whole state, so all three go every time.
  ///
  /// The sender (FR-SR-16) goes only when it changed: the API keeps one it is
  /// not sent, and checks a new address with the email service, which need
  /// not be asked when only a link changed. A cleared one goes empty.
  /// Nothing is sent when nothing differs from what the API holds.
  Future<void> saveEmailLinks({
    required String? emailVerificationUrl,
    required String? passwordResetUrl,
    required String? registrationInvitationUrl,
    String? senderAddress,
    String? senderName,
  }) async {
    final current = state;
    final verification = normalizeEmailLink(emailVerificationUrl);
    final reset = normalizeEmailLink(passwordResetUrl);
    final invitation = normalizeEmailLink(registrationInvitationUrl);
    final address = normalizeEmailLink(senderAddress);
    final name = normalizeEmailLink(senderName);
    final known = current is SignInSettingsLoaded ? current.scope : null;
    // A sender not given at all is left as it is.
    final addressChanged =
        senderAddress != null && address != known?.emailSenderAddress;
    final nameChanged = senderName != null && name != known?.emailSenderName;

    if (known != null &&
        verification == known.emailVerificationUrl &&
        reset == known.passwordResetUrl &&
        invitation == known.registrationInvitationUrl &&
        !addressChanged &&
        !nameChanged) {
      acknowledgeLinks();

      return;
    }

    await _write(
      SignInSettingsAction.emailLinks,
      (repository) => repository.setEmailLinks(
        id: arg,
        emailVerificationUrl: verification,
        passwordResetUrl: reset,
        registrationInvitationUrl: invitation,
        senderAddress: addressChanged ? address ?? '' : null,
        senderName: nameChanged ? name ?? '' : null,
      ),
      merge: (answer, known) => answer.withPrivacySettingsOf(known),
    );
  }

  /// Drops the saved notice and any refused save, so a later edit starts
  /// clean.
  void acknowledgeLinks() {
    if (state case final SignInSettingsLoaded loaded) {
      state = SignInSettingsLoaded(
        loaded.scope,
        inFlight: loaded.inFlight,
        googleSignInFailure: loaded.googleSignInFailure,
        registrationModeFailure: loaded.registrationModeFailure,
      );
    }
  }

  Future<void> _write(
    SignInSettingsAction action,
    Future<Result<Scope>> Function(ScopeRepository repository) send, {
    required Scope Function(Scope answer, Scope known) merge,
  }) async {
    final current = state;

    if (current is! SignInSettingsLoaded ||
        current.isBusy ||
        current.isReadOnly) {
      return;
    }

    // A new write clears the refusal it would replace; the others stay.
    state = SignInSettingsLoaded(
      current.scope,
      inFlight: action,
      googleSignInFailure: action == SignInSettingsAction.googleSignIn
          ? null
          : current.googleSignInFailure,
      registrationModeFailure: action == SignInSettingsAction.registrationMode
          ? null
          : current.registrationModeFailure,
      linksFailure: action == SignInSettingsAction.emailLinks
          ? null
          : current.linksFailure,
    );

    final epoch = this.epoch;
    final result = await send(ref.read(scopeRepositoryProvider));

    // Reset since it was asked: the answer is an earlier build's.
    if (!isCurrent(epoch)) {
      return;
    }

    if (result.isSuccess) {
      // Home shows the Google sign-in badge and count.
      ref.markHomeDataStale();
    }

    // AF-41c — a 409 to a switch means the scope moved under the user (the
    // Google switch or the mode changed elsewhere): it is read again, the
    // controls still waiting, so they settle on the truth beside the API's
    // message. A refused links save keeps what is typed instead (AF-31d), and
    // a scope that cannot be read again stays the one last confirmed.
    var known = current.scope;

    if (result.failureOrNull?.kind == FailureKind.conflict &&
        action != SignInSettingsAction.emailLinks) {
      final fresh = await ref.read(scopeRepositoryProvider).getById(arg);

      if (!isCurrent(epoch)) {
        return;
      }

      known = fresh.valueOrNull ?? known;
    }

    state = result.fold(
      onSuccess: (answer) => SignInSettingsLoaded(
        merge(answer, current.scope),
        googleSignInFailure: action == SignInSettingsAction.googleSignIn
            ? null
            : current.googleSignInFailure,
        registrationModeFailure: action == SignInSettingsAction.registrationMode
            ? null
            : current.registrationModeFailure,
        linksFailure: action == SignInSettingsAction.emailLinks
            ? null
            : current.linksFailure,
        linksSaved: action == SignInSettingsAction.emailLinks,
      ),
      // The scope on screen stays the one the API last confirmed.
      onFailure: (failure) => SignInSettingsLoaded(
        known,
        googleSignInFailure: action == SignInSettingsAction.googleSignIn
            ? failure
            : current.googleSignInFailure,
        registrationModeFailure: action == SignInSettingsAction.registrationMode
            ? failure
            : current.registrationModeFailure,
        linksFailure: action == SignInSettingsAction.emailLinks
            ? failure
            : current.linksFailure,
      ),
    );
  }
}
