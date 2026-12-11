/// An application as the API describes one.
class Application {
  const Application({
    required this.id,
    required this.name,
    required this.ownerId,
    this.scopeId,
    this.isDeleted = false,
    this.canSendRegistrationInvitations = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;

  /// The person who owns it. FR-AP-08: the interface resolves this to a person
  /// where it can, and shows the identifier where it cannot.
  final String ownerId;

  final String? scopeId;
  final bool isDeleted;

  /// UC-83 — whether the application may send its scope's registration
  /// invitations with its own token. Off until an owner turns it on.
  final bool canSendRegistrationInvitations;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// The same application, allowed or not to send invitations.
  Application withInvitationPermission(bool enabled) => Application(
    id: id,
    name: name,
    ownerId: ownerId,
    scopeId: scopeId,
    isDeleted: isDeleted,
    canSendRegistrationInvitations: enabled,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
