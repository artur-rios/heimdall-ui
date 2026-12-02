/// How people may join a scope, or Heimdall itself (FR-RG-04, FR-RG-07).
///
/// Two independent questions follow from it: whether an invitation code is
/// accepted, and whether anyone may sign up unasked. `selfRegistrationEnabled`
/// on a scope is the API's own answer to the second, and is shown as sent.
enum RegistrationMode {
  closed(label: 'Closed', description: "Only the scope's owners add people."),
  inviteOnly(
    label: 'Invite only',
    description: 'People join with an invitation code.',
  ),
  openWithInvites(
    label: 'Open with invites',
    description: 'Anyone can sign up, and invitation codes also work.',
  ),
  openWithoutInvites(
    label: 'Open without invites',
    description: 'Anyone can sign up; invitations are off.',
  );

  const RegistrationMode({required this.label, required this.description});

  /// The mode's name as a person reads it.
  final String label;

  /// One sentence saying what the mode lets people do.
  final String description;

  /// The modes Heimdall's own sign-up offers: administrators join only by
  /// invitation, never unasked.
  static const List<RegistrationMode> heimdallModes = <RegistrationMode>[
    closed,
    inviteOnly,
  ];

  /// What the mode means for Heimdall's own sign-up, which has no scope and
  /// no owners: System Admins add administrators, or administrators join by
  /// invitation. Only the [heimdallModes] are described.
  String get heimdallDescription => switch (this) {
    closed => 'Only System Admins add administrators.',
    inviteOnly => 'Administrators join with an invitation code.',
    openWithInvites || openWithoutInvites => description,
  };

  /// Whether an invitation code lets someone join.
  bool get acceptsInvitations => this == inviteOnly || this == openWithInvites;

  /// Whether anyone may create an account without being invited.
  bool get opensSelfRegistration =>
      this == openWithInvites || this == openWithoutInvites;
}
