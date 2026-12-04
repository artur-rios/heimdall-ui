import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import 'registration_invitation.dart';

/// The registration invitations UI-42 sends, lists and revokes, for a scope
/// or for Heimdall alike.
abstract interface class RegistrationInvitationRepository {
  /// Invites each of [emails] to [target], each invitation valid for
  /// [lifetime]. Answers the outcome of every address, in the order sent.
  ///
  /// Heimdall's invitations say their [kind]; the API refuses one without it.
  /// A scope's take none. A customer invitation may grant [complimentaryPlan]
  /// (a plan code) free, until [complimentaryUntil] or with no end.
  Future<Result<List<InvitationSendResult>>> send(
    InvitationTarget target, {
    required List<String> emails,
    required Duration lifetime,
    InvitationKind? kind,
    String? complimentaryPlan,
    DateTime? complimentaryUntil,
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
