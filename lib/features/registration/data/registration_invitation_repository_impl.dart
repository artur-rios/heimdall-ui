import 'package:heimdall_api_client/api.dart' as api;

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../domain/registration_invitation.dart';
import '../domain/registration_invitation_repository.dart';

/// [RegistrationInvitationRepository] over the generated client.
///
/// A scope's invitations and Heimdall's have the same shape at different
/// addresses; [InvitationTarget] picks the address and nothing else differs.
class ApiRegistrationInvitationRepository
    implements RegistrationInvitationRepository {
  const ApiRegistrationInvitationRepository(this._client);

  final api.RegistrationInvitationClient _client;

  @override
  Future<Result<List<InvitationSendResult>>> send(
    InvitationTarget target, {
    required List<String> emails,
    required Duration lifetime,
    InvitationKind? kind,
    String? complimentaryPlan,
    DateTime? complimentaryUntil,
  }) async {
    try {
      final body = api.SendRegistrationInvitationsCommand(
        kind: kind?.wire,
        complimentaryPlan: complimentaryPlan,
        complimentaryUntil: complimentaryUntil,
        emails: emails,
        lifetimeInSeconds: lifetime.inSeconds,
      );
      final response = await switch (target) {
        ScopeTarget(:final scopeId) =>
          _client.registrationInvitationSendForScope(id: scopeId, body: body),
        HeimdallTarget() => _client.registrationInvitationSendForHeimdall(
          body: body,
        ),
      };

      if (response.success != true) {
        return FailureResult<List<InvitationSendResult>>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      // Without its results a send cannot say what became of any address,
      // which an empty list would misreport as nothing sent.
      final results = response.data?.results;

      if (results == null) {
        return const FailureResult<List<InvitationSendResult>>(
          _incompleteResponse,
        );
      }

      return Success<List<InvitationSendResult>>(
        results.map(_sendResultFrom).toList(growable: false),
      );
    } catch (error, stackTrace) {
      // A refused target (409: its mode takes no invitations), a forbidden
      // one, and an outcome this client does not know all keep their kind.
      return FailureResult<List<InvitationSendResult>>(
        failureFromRequest(error, stackTrace),
      );
    }
  }

  @override
  Future<Result<Page<RegistrationInvitation>>> list(
    InvitationTarget target, {
    InvitationStatus? status,
    int pageNumber = 1,
    int pageSize = 20,
  }) async {
    try {
      final wireStatus = status == null ? null : _statusToWire(status);
      final response = await switch (target) {
        ScopeTarget(:final scopeId) =>
          _client.registrationInvitationListForScope(
            id: scopeId,
            status: wireStatus,
            pageNumber: pageNumber,
            pageSize: pageSize,
          ),
        HeimdallTarget() => _client.registrationInvitationListForHeimdall(
          status: wireStatus,
          pageNumber: pageNumber,
          pageSize: pageSize,
        ),
      };

      if (response.success != true) {
        return FailureResult<Page<RegistrationInvitation>>(
          Failure(
            kind: FailureKind.validation,
            errors: response.errors ?? const <String>[],
          ),
        );
      }

      final items =
          (response.data ?? const <api.RegistrationInvitationOutput>[])
              .map(_invitationFrom)
              .toList(growable: false);

      return Success<Page<RegistrationInvitation>>(
        Page<RegistrationInvitation>(
          items: items,
          pageNumber: response.pageNumber ?? pageNumber,
          pageSize: response.pageSize ?? pageSize,
          totalItems: response.totalItems ?? items.length,
          totalPages: response.totalPages ?? 1,
        ),
      );
    } catch (error, stackTrace) {
      return FailureResult<Page<RegistrationInvitation>>(
        failureFromRequest(error, stackTrace),
      );
    }
  }

  @override
  Future<Result<void>> revoke(
    InvitationTarget target,
    String invitationId,
  ) async {
    try {
      final response = await switch (target) {
        ScopeTarget(:final scopeId) =>
          _client.registrationInvitationRevokeForScope(
            id: scopeId,
            invitationId: invitationId,
          ),
        HeimdallTarget() => _client.registrationInvitationRevokeForHeimdall(
          invitationId: invitationId,
        ),
      };

      return response.success == true
          ? const Success<void>(null)
          : FailureResult<void>(
              Failure(
                kind: FailureKind.validation,
                errors: response.errors ?? const <String>[],
              ),
            );
    } catch (error, stackTrace) {
      // FR-RG-10: an invitation used or revoked meanwhile answers 409, and a
      // gone one 404; the screen reloads on either, which it can only do
      // because the kind survives.
      return FailureResult<void>(failureFromRequest(error, stackTrace));
    }
  }
}

/// A successful envelope that nonetheless lacks what the flow needs. It should
/// not happen; saying so plainly beats a null dereference if it ever does.
const Failure _incompleteResponse = Failure(
  kind: FailureKind.unknown,
  errors: <String>['The API returned an incomplete response.'],
);

api.RegistrationInvitationStatuses _statusToWire(InvitationStatus status) =>
    switch (status) {
      InvitationStatus.pending => api.RegistrationInvitationStatuses.pending,
      InvitationStatus.used => api.RegistrationInvitationStatuses.used,
      InvitationStatus.revoked => api.RegistrationInvitationStatuses.revoked,
      InvitationStatus.expired => api.RegistrationInvitationStatuses.expired,
      InvitationStatus.exhausted =>
        api.RegistrationInvitationStatuses.exhausted,
    };

/// A status this client does not know throws, so the page fails with
/// `kUnexpectedResponseMessage` rather than showing a guess.
InvitationStatus _statusFrom(
  api.RegistrationInvitationStatuses? status,
) => switch (status) {
  api.RegistrationInvitationStatusesKnown(:final value) => switch (value) {
    api.RegistrationInvitationStatusesValue.pending => InvitationStatus.pending,
    api.RegistrationInvitationStatusesValue.used => InvitationStatus.used,
    api.RegistrationInvitationStatusesValue.revoked => InvitationStatus.revoked,
    api.RegistrationInvitationStatusesValue.expired => InvitationStatus.expired,
    api.RegistrationInvitationStatusesValue.exhausted =>
      InvitationStatus.exhausted,
  },
  api.RegistrationInvitationStatusesUnknown(:final rawValue) =>
    throw FormatException('Unknown invitation status', rawValue),
  null => throw const FormatException('Missing invitation status'),
};

InvitationSendOutcome _outcomeFrom(api.InvitationSendOutcomes? outcome) =>
    switch (outcome) {
      api.InvitationSendOutcomesKnown(:final value) => switch (value) {
        api.InvitationSendOutcomesValue.sent => InvitationSendOutcome.sent,
        api.InvitationSendOutcomesValue.alreadyRegistered =>
          InvitationSendOutcome.alreadyRegistered,
        api.InvitationSendOutcomesValue.coolingDown =>
          InvitationSendOutcome.coolingDown,
        api.InvitationSendOutcomesValue.invalid =>
          InvitationSendOutcome.invalid,
      },
      api.InvitationSendOutcomesUnknown(:final rawValue) =>
        throw FormatException('Unknown invitation send outcome', rawValue),
      null => throw const FormatException('Missing invitation send outcome'),
    };

InvitationSendResult _sendResultFrom(api.InvitationSendResult result) =>
    InvitationSendResult(
      email: result.email ?? '',
      outcome: _outcomeFrom(result.outcome),
      expiresAt: result.expiresAt,
    );

RegistrationInvitation _invitationFrom(
  api.RegistrationInvitationOutput output,
) => RegistrationInvitation(
  id: output.id ?? '',
  email: output.email ?? '',
  status: _statusFrom(output.status),
  createdAt: output.createdAt ?? _missing('createdAt'),
  expiresAt: output.expiresAt ?? _missing('expiresAt'),
  usedAt: output.usedAt,
  revokedAt: output.revokedAt,
  invitedByName: output.invitedByName,
  invitedByApplicationName: output.invitedByApplicationName,
  kind: _kindFrom(output.kind),
  complimentaryPlan: output.complimentaryPlan,
  complimentaryUntil: output.complimentaryUntil,
);

/// A kind this client doesn't know yet reads as none rather than failing the
/// whole list.
InvitationKind? _kindFrom(
  api.RegistrationInvitationKinds? kind,
) => switch (kind) {
  api.RegistrationInvitationKindsKnown(:final value) => switch (value) {
    api.RegistrationInvitationKindsValue.scopeUser => InvitationKind.scopeUser,
    api.RegistrationInvitationKindsValue.systemAdmin =>
      InvitationKind.systemAdmin,
    api.RegistrationInvitationKindsValue.customer => InvitationKind.customer,
  },
  api.RegistrationInvitationKindsUnknown() || null => null,
};

/// An invitation without its dates cannot be listed honestly.
Never _missing(String field) =>
    throw FormatException('Invitation without $field');
