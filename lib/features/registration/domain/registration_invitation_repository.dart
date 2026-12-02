import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import 'registration_invitation.dart';

/// The registration invitations UI-42 sends, lists and revokes, for a scope
/// or for Heimdall alike.
abstract interface class RegistrationInvitationRepository {
  /// Invites each of [emails] to [target], each invitation valid for
  /// [lifetime]. Answers the outcome of every address, in the order sent.
  Future<Result<List<InvitationSendResult>>> send(
    InvitationTarget target, {
    required List<String> emails,
    required Duration lifetime,
  });

  /// One page of [target]'s invitations, newest first, only those of
  /// [status] when one is given.
  Future<Result<Page<RegistrationInvitation>>> list(
    InvitationTarget target, {
    InvitationStatus? status,
    int pageNumber = 1,
    int pageSize = 20,
  });

  /// Revokes a pending invitation, so its code no longer works.
  Future<Result<void>> revoke(InvitationTarget target, String invitationId);
}

final Provider<RegistrationInvitationRepository>
registrationInvitationRepositoryProvider =
    Provider<RegistrationInvitationRepository>(
      (ref) => throw UnimplementedError(
        'registrationInvitationRepositoryProvider must be overridden',
      ),
    );
