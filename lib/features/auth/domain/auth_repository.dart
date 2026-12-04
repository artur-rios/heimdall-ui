import '../../../core/result/result.dart';
import '../../../core/storage/token_store.dart';
import '../../registration/domain/registration_invitation.dart';
import '../../registration/domain/registration_mode.dart';
import 'two_factor.dart';

/// What a login attempt produced.
sealed class LoginOutcome {
  const LoginOutcome();
}

/// Credentials were enough on their own.
final class LoggedIn extends LoginOutcome {
  const LoggedIn(this.token);

  final AuthToken token;
}

/// Credentials were accepted, and a second factor is now required.
final class TwoFactorRequired extends LoginOutcome {
  const TwoFactorRequired({
    required this.challengeToken,
    required this.availableMethods,
  });

  final String challengeToken;
  final List<String> availableMethods;
}

/// What the API says of an invitation code before anyone signs up with it
/// (FR-RG-12).
class InvitationCodeCheck {
  const InvitationCodeCheck({required this.valid, this.expiresAt});

  /// Whether the code would be accepted now. The API answers `false` alike
  /// for a code that is malformed, unknown, spent or another target's.
  final bool valid;

  /// When a valid code lapses; `null` for an invalid one.
  final DateTime? expiresAt;
}

/// The authentication operations the session depends on.
///
/// Implemented in `features/auth/data` over the generated client, and faked in
/// tests — which is why nothing here mentions a transport.
abstract interface class AuthRepository {
  /// [scopeId] is the scope being entered: the one the calling application
  /// named, or else the build's own. Without it the API finds only
  /// administrators: a User's email is unique only within their scope.
  Future<Result<LoginOutcome>> login({
    required String email,
    required String password,
    String? scopeId,
  });

  /// Answers a login challenge.
  ///
  /// The API takes a generated code and a recovery code in separate fields, so
  /// [isRecoveryCode] decides which one [code] is sent as.
  Future<Result<AuthToken>> verifySecondFactor({
    required String challengeToken,
    required String code,
    bool isRecoveryCode,
  });

  /// UC-46 — asks for a fresh email code for an outstanding challenge.
  ///
  /// The API answers alike whether or not it sent one (AF-46a…AF-46e), so a
  /// success here means only that the request was taken.
  Future<Result<void>> resendSecondFactorCode({required String challengeToken});

  /// Asks the API to mail a password reset link.
  ///
  /// Carries no result beyond success, deliberately: the API answers the same
  /// way whether or not the address belongs to anyone, so there is nothing here
  /// that could tell a caller which it was.
  Future<Result<void>> requestPasswordRecovery({required String email});

  /// Sets a new password from the token in a recovery link.
  ///
  /// The token is the only credential someone who has lost their password can
  /// present, so it travels in the body and is never stored.
  Future<Result<void>> resetPassword({
    required String token,
    required String newPassword,
  });

  /// Confirms an email address from the token in a verification link.
  ///
  /// Returns the envelope's `messages`, because an address that was already
  /// verified answers successfully too (AF-05d) and the wording is the only
  /// thing that tells the two apart.
  Future<Result<List<String>>> verifyEmail({required String token});

  /// Asks for a fresh verification email.
  ///
  /// Takes no argument: the API reads the person from the bearer token, so a
  /// caller can only ever ask for their own — and an anonymous caller cannot
  /// ask at all.
  Future<Result<void>> resendVerificationEmail();

  /// Exchanges a Google ID token for a Heimdall token.
  ///
  /// [scopeId] is the scope being entered, which the calling application named
  /// — the first exchange for a Google account in a scope creates the Google
  /// User, every later one authenticates it.
  ///
  /// [invitationCode] is the code typed on `/sign-up` (FR-RG-15): it lets the
  /// first exchange create the Google User in a scope that accepts
  /// invitations.
  Future<Result<AuthToken>> signInWithGoogle({
    required String idToken,
    String? scopeId,
    String? invitationCode,
  });

  /// UI-43 — creates a password User in [scopeId] with an invitation code.
  ///
  /// The account exists, its address verified, once this succeeds: there is
  /// no confirmation link. [invitationCode] travels as given; the API ignores
  /// case, hyphens and spaces. The API's refusals keep their kind: `403` for a
  /// scope that is closed or wants a code, `400` for a code that is not valid,
  /// `409` for an address that already has an account.
  Future<Result<void>> register({
    required String name,
    required String email,
    required String password,
    required String scopeId,
    required String invitationCode,
  });

  /// UI-44 — creates a System Admin with a Heimdall invitation code, refused
  /// with `403` while Heimdall's sign-up is closed.
  Future<Result<void>> registerAdmin({
    required String name,
    required String email,
    required String password,
    required String invitationCode,
  });

  /// UI-47 — creates a verified Scope Admin with no scope, and their customer
  /// account, with a Heimdall `customer` invitation code (UC-74). Refused with
  /// `403` while Heimdall's sign-up is closed, `400` for a code that is not a
  /// valid customer code, and `409` for an address that has an account.
  Future<Result<void>> registerCustomer({
    required String name,
    required String email,
    required String password,
    required String invitationCode,
  });

  /// Asks whether [code] would be accepted by [scopeId], or by Heimdall when
  /// [scopeId] is `null`. With [kind], only a code of that kind is valid; a
  /// Heimdall code without one is asked about as a System Admin's.
  Future<Result<InvitationCodeCheck>> checkInvitationCode({
    required String code,
    String? scopeId,
    InvitationKind? kind,
  });

  /// How people join [scopeId], or Heimdall when [scopeId] is `null`. Open to
  /// anonymous callers: it decides what the sign-in screen offers.
  Future<Result<RegistrationMode>> registrationMode({String? scopeId});

  /// Ends the caller's Google-authenticated session at the API. Takes no
  /// argument: the Google User is read from the bearer token.
  Future<Result<void>> signOutFromGoogle();

  /// Reads the caller's own two-factor configuration.
  ///
  /// Takes no argument for the same reason the rest of these do not: the API
  /// reads the person from the bearer token, so a caller can only ever ask
  /// about themselves. A caller who has never set it up is answered with every
  /// flag false; a Google User is refused, which is permanent rather than a
  /// fault.
  Future<Result<TwoFactorStatus>> twoFactorStatus();

  /// Starts enabling [method].
  ///
  /// The API asks for the caller's [currentPassword] first (FR-AU-17), and
  /// refuses a wrong one with `401` under a token that is still good.
  ///
  /// An authenticator method comes back with an `otpAuthUri`; the email method
  /// comes back saying a code was sent.
  Future<Result<TwoFactorSetup>> enableTwoFactor(
    TwoFactorMethod method, {
    required String currentPassword,
  });

  /// Confirms a setup with the code the person received or generated.
  ///
  /// Returns the recovery codes, which the API issues exactly once — which is
  /// why AF-09c makes the screen refuse to leave until they are acknowledged.
  ///
  /// A success revokes the token that asked (FR-AU-28), as turning the feature
  /// off and regenerating the codes do: nothing more is asked under it.
  Future<Result<List<String>>> confirmTwoFactor({
    required TwoFactorMethod method,
    required String code,
  });

  /// Turns two-factor authentication off.
  ///
  /// The API requires the current [password] together with a second factor —
  /// a generated [code] or a [recoveryCode] — and refuses either half alone
  /// (UC-39), so disabling is exactly as hard as signing in.
  Future<Result<void>> disableTwoFactor({
    String? password,
    String? code,
    String? recoveryCode,
  });

  /// Issues a fresh set of recovery codes, invalidating the current ones.
  Future<Result<List<String>>> regenerateRecoveryCodes({
    String? code,
    String? recoveryCode,
  });
}
