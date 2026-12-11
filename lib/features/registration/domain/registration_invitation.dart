/// Whose invitations an operation addresses: one scope's, or Heimdall's own
/// (administrators').
///
/// Compared by value, so two targets naming the same scope key the same
/// provider family entry.
sealed class InvitationTarget {
  const InvitationTarget();
}

/// The invitations of the scope [scopeId].
final class ScopeTarget extends InvitationTarget {
  const ScopeTarget(this.scopeId);

  final String scopeId;

  @override
  bool operator ==(Object other) =>
      other is ScopeTarget && other.scopeId == scopeId;

  @override
  int get hashCode => Object.hash(ScopeTarget, scopeId);

  @override
  String toString() => 'ScopeTarget($scopeId)';
}

/// Heimdall's own invitations, which create System Admins.
final class HeimdallTarget extends InvitationTarget {
  const HeimdallTarget();

  @override
  bool operator ==(Object other) => other is HeimdallTarget;

  @override
  int get hashCode => (HeimdallTarget).hashCode;

  @override
  String toString() => 'HeimdallTarget()';
}

/// What an invitation registers (FR-RI-25): a scope's invitations always
/// register its users; Heimdall's register a System Admin or a customer, and
/// must say which.
enum InvitationKind {
  scopeUser('scopeUser', 'Scope user'),
  systemAdmin('systemAdmin', 'System Admin'),
  customer('customer', 'Customer');

  const InvitationKind(this.wire, this.label);

  /// The name the API reads and writes.
  final String wire;

  final String label;
}

/// Where an invitation stands (FR-RG-10).
enum InvitationStatus {
  pending('Pending'),
  used('Used'),
  revoked('Revoked'),
  expired('Expired'),
  exhausted('Exhausted');

  const InvitationStatus(this.label);

  final String label;
}

/// One registration invitation as the list shows it. The code itself is never
/// read back: the API keeps only its digest.
class RegistrationInvitation {
  const RegistrationInvitation({
    required this.id,
    required this.email,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.usedAt,
    this.revokedAt,
    this.invitedByName,
    this.invitedByApplicationName,
    this.kind,
    this.complimentaryPlan,
    this.complimentaryUntil,
  });

  final String id;
  final String email;
  final InvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? usedAt;
  final DateTime? revokedAt;

  /// Who sent it, or `null` when that person is gone.
  final String? invitedByName;

  /// FR-RI-26 — the application that sent it with its own token, while it
  /// exists; `null` when a person sent it.
  final String? invitedByApplicationName;

  /// What it registers; `null` only if the API left it out.
  final InvitationKind? kind;

  /// The plan code a customer invitation grants free, if any.
  final String? complimentaryPlan;

  /// When that free plan ends; `null` for no end, or no free plan.
  final DateTime? complimentaryUntil;
}

/// What became of one address in a send (FR-RG-09).
enum InvitationSendOutcome {
  sent('Sent'),
  alreadyRegistered('Already registered'),
  coolingDown('Sent recently — try again in a few minutes'),
  invalid('Not a valid address');

  const InvitationSendOutcome(this.label);

  final String label;
}

/// The outcome of one address in a send.
class InvitationSendResult {
  const InvitationSendResult({
    required this.email,
    required this.outcome,
    this.expiresAt,
  });

  final String email;
  final InvitationSendOutcome outcome;

  /// When the invitation sent lapses; `null` unless it was [sent].
  final DateTime? expiresAt;
}
