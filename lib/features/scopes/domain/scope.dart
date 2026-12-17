import '../../registration/domain/registration_mode.dart';

/// A scope as the API describes one.
///
/// The generated output makes every field nullable because one shape serves
/// several endpoints. Here the fields the interface renders are non-nullable
/// with defined fallbacks, so no screen has to decide what an absent name means.
class Scope {
  const Scope({
    required this.id,
    required this.name,
    required this.description,
    this.googleSignInEnabled = false,
    this.selfRegistrationEnabled = false,
    this.registrationMode = RegistrationMode.closed,
    this.emailVerificationUrl,
    this.passwordResetUrl,
    this.registrationInvitationUrl,
    this.emailSenderAddress,
    this.emailSenderName,
    this.defaultLegalBasis,
    this.privacyNoticeUri,
    this.isDeleted = false,
    this.ownerIds = const <String>[],
    this.customerAccountId,
    this.customerAccountFrozen = false,
    this.customerAccountSuspended = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String description;

  /// Whether people may sign in to this scope with Google. UI-15 toggles it,
  /// on UI-31's screen.
  final bool googleSignInEnabled;

  /// Whether people may create their own account in this scope (UC-47), as
  /// the API reports it: it follows from [registrationMode].
  final bool selfRegistrationEnabled;

  /// How people join this scope (FR-RG-04). UI-41 sets it.
  final RegistrationMode registrationMode;

  /// Where this scope's verification and sign-up confirmation emails link to,
  /// or `null` for Heimdall's default. UI-31 sets it.
  final String? emailVerificationUrl;

  /// Where this scope's password-reset emails link to, or `null` for
  /// Heimdall's default. UI-31 sets it.
  final String? passwordResetUrl;

  /// Where this scope's invitation emails link to, or `null` for Heimdall's
  /// sign-up page (FR-RG-06).
  final String? registrationInvitationUrl;

  /// The address this scope's users' email comes from, or `null` for
  /// Heimdall's (FR-SR-16). UI-31 sets it.
  final String? emailSenderAddress;

  /// The name this scope's users see as the sender of its email, or `null`
  /// for Heimdall's (FR-SR-16). UI-31 sets it.
  final String? emailSenderName;

  /// The lawful basis the scope processes its users' data on, as the API's
  /// `LegalBases` value, or `null` for the deployment default (NFR-23).
  ///
  /// Nothing here shows or edits it. It is carried because the API replaces
  /// it on every update — a value left out of the request is cleared — so an
  /// edit to the name or description has to send it back unchanged.
  final int? defaultLegalBasis;

  /// Where the scope publishes its own privacy notice, or `null` if it has
  /// none. Carried for the same reason as [defaultLegalBasis].
  final String? privacyNoticeUri;

  /// Whether the scope has been logically deleted. The listing shows these only
  /// when the user asks for them.
  final bool isDeleted;

  final List<String> ownerIds;

  /// The customer account that pays for the scope (FR-BI-04); `null` for an
  /// unbilled one.
  final String? customerAccountId;

  /// Whether that account is frozen — its holder gone, logically deleted or
  /// suspended for erasure — which leaves the scope taking no new users until
  /// a System Admin moves it to an owner's account (UC-82).
  final bool customerAccountFrozen;

  /// Whether that account is suspended for a lapse (missed payments, an ended
  /// subscription or grant).
  final bool customerAccountSuspended;

  /// Whether the scope can be created in or changed: not while its paying
  /// account is suspended, when the API answers every such request with 402.
  /// Reading, exporting and deleting stay open.
  bool get acceptsChanges => !customerAccountSuspended;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get ownerCount => ownerIds.length;

  /// Whether any of the three email links overrides Heimdall's default.
  bool get hasCustomEmailLinks =>
      emailVerificationUrl != null ||
      passwordResetUrl != null ||
      registrationInvitationUrl != null;

  /// This scope, with the privacy settings of [other].
  ///
  /// The update, Google Sign-In, self-registration, registration-mode and
  /// email-links endpoints answer with outputs that do not carry those
  /// settings, so the record the API returns from them is merged with the one
  /// already known rather than read as having none. It carries the account
  /// fields of [other] too (id, frozen and suspended): the scope's account is
  /// the one those answers were given for.
  Scope withPrivacySettingsOf(Scope other) => Scope(
    id: id,
    name: name,
    description: description,
    googleSignInEnabled: googleSignInEnabled,
    selfRegistrationEnabled: selfRegistrationEnabled,
    registrationMode: registrationMode,
    emailVerificationUrl: emailVerificationUrl,
    passwordResetUrl: passwordResetUrl,
    registrationInvitationUrl: registrationInvitationUrl,
    emailSenderAddress: emailSenderAddress,
    emailSenderName: emailSenderName,
    defaultLegalBasis: other.defaultLegalBasis,
    privacyNoticeUri: other.privacyNoticeUri,
    isDeleted: isDeleted,
    ownerIds: ownerIds,
    customerAccountId: other.customerAccountId,
    customerAccountFrozen: other.customerAccountFrozen,
    customerAccountSuspended: other.customerAccountSuspended,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  /// This scope, with the self-registration state and registration mode of
  /// [other].
  ///
  /// An older API's Google Sign-In endpoint does not carry them, so its answer
  /// is merged with the scope already known rather than read as "closed". It
  /// carries the account fields of [other] too (id, frozen and
  /// suspended).
  Scope withSelfRegistrationOf(Scope other) => Scope(
    id: id,
    name: name,
    description: description,
    googleSignInEnabled: googleSignInEnabled,
    selfRegistrationEnabled: other.selfRegistrationEnabled,
    registrationMode: other.registrationMode,
    emailVerificationUrl: emailVerificationUrl,
    passwordResetUrl: passwordResetUrl,
    registrationInvitationUrl: registrationInvitationUrl,
    emailSenderAddress: emailSenderAddress,
    emailSenderName: emailSenderName,
    defaultLegalBasis: defaultLegalBasis,
    privacyNoticeUri: privacyNoticeUri,
    isDeleted: isDeleted,
    ownerIds: ownerIds,
    customerAccountId: other.customerAccountId,
    customerAccountFrozen: other.customerAccountFrozen,
    customerAccountSuspended: other.customerAccountSuspended,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
