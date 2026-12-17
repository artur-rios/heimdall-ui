import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../../registration/domain/registration_mode.dart';
import 'scope.dart';

/// The scope operations the interface depends on.
///
/// Implemented in `features/scopes/data` over the generated client, and faked
/// in tests — which is why nothing here mentions a transport.
abstract interface class ScopeRepository {
  /// Reads one page of scopes.
  ///
  /// The API decides what the caller may see: a System Admin gets every scope,
  /// a Scope Admin only the ones they own (AF-10c). Nothing here filters by
  /// ownership, because the interface is not the authority on that.
  Future<Result<Page<Scope>>> list({
    String? name,
    bool includeDeleted = false,
    int pageNumber = 1,
    int pageSize = 20,
  });

  /// Creates a scope.
  ///
  /// [ownerIds] names the persons who will own it. Whether each is a usable
  /// Scope Admin is the API's question, not this layer's — AF-11c is what its
  /// answer looks like when one is not.
  Future<Result<Scope>> create({
    required String name,
    required String description,
    required List<String> ownerIds,
  });

  /// Reads one scope.
  ///
  /// [includeDeleted] is on by default for the detail screen: AF-12d shows a
  /// logically deleted scope read-only, and it cannot do that if the API is
  /// asked to pretend the scope is gone.
  Future<Result<Scope>> getById(String id, {bool includeDeleted = true});

  /// Updates a scope's name and description.
  ///
  /// The API replaces every field it accepts, so [defaultLegalBasis] and
  /// [privacyNoticeUri] are required: an update that left them out would clear
  /// them. Pass the values the scope already holds to keep them.
  Future<Result<Scope>> update({
    required String id,
    required String name,
    required String description,
    required int? defaultLegalBasis,
    required String? privacyNoticeUri,
  });

  /// Turns Google Sign-In on or off for a scope.
  ///
  /// Returns the scope as the API now holds it, so the control settles on the
  /// confirmed state rather than on the one it was moved to.
  Future<Result<Scope>> setGoogleSignIn({
    required String id,
    required bool enabled,
  });

  /// Opens or closes self-registration for a scope (UC-47 toggle).
  ///
  /// Returns the scope as the API now holds it, so the control settles on the
  /// confirmed state rather than on the one it was moved to.
  Future<Result<Scope>> setSelfRegistration({
    required String id,
    required bool enabled,
  });

  /// Sets how people join a scope (UI-41, FR-RG-04).
  ///
  /// Returns the scope as the API now holds it. Closing a scope while Google
  /// Sign-In is on, like turning it on while the scope is closed, answers
  /// `409` with the API's reason.
  Future<Result<Scope>> setRegistrationMode({
    required String id,
    required RegistrationMode mode,
  });

  /// Sets the links the scope's verification, password-reset and invitation
  /// emails point at. All three are sent every time: the API treats the body
  /// as the whole state, so a link left out — or `null` — is cleared and
  /// Heimdall's default applies again.
  ///
  /// The sender is the other way round (FR-SR-16): a [senderAddress] or
  /// [senderName] left `null` is not sent and the API keeps it, and an empty
  /// one clears it, so Heimdall's own sender applies again.
  Future<Result<Scope>> setEmailLinks({
    required String id,
    required String? emailVerificationUrl,
    required String? passwordResetUrl,
    required String? registrationInvitationUrl,
    String? senderAddress,
    String? senderName,
  });

  /// Logically deletes a scope. The record is hidden, not erased. The API
  /// has no restore: only an operator can undo it, in the database,
  /// within the retention window.
  Future<Result<void>> delete(String id);

  /// Permanently deletes a scope and everything it holds. Nothing survives it,
  /// which is why UI-13 makes the user type the scope's name first.
  Future<Result<void>> hardDelete(String id);
}
