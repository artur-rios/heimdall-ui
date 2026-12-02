import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';

void main() {
  test('GivenEachMode_WhenAsked_ThenAcceptsAndOpensMatchTheTable', () {
    // Given — the table in the global constraints: a mode accepts invitations
    // when InviteOnly or OpenWithInvites, and opens self-registration when
    // OpenWithInvites or OpenWithoutInvites.
    const table = <RegistrationMode, (bool accepts, bool opens)>{
      RegistrationMode.closed: (false, false),
      RegistrationMode.inviteOnly: (true, false),
      RegistrationMode.openWithInvites: (true, true),
      RegistrationMode.openWithoutInvites: (false, true),
    };

    for (final mode in RegistrationMode.values) {
      // When
      final accepts = mode.acceptsInvitations;
      final opens = mode.opensSelfRegistration;

      // Then
      expect((accepts, opens), table[mode], reason: mode.name);
    }
  });

  test('GivenEachMode_WhenLabelled_ThenTheLabelAndDescriptionAreTheSpecs', () {
    // Given
    const expected = <RegistrationMode, (String, String)>{
      RegistrationMode.closed: (
        'Closed',
        "Only the scope's owners add people.",
      ),
      RegistrationMode.inviteOnly: (
        'Invite only',
        'People join with an invitation code.',
      ),
      RegistrationMode.openWithInvites: (
        'Open with invites',
        'Anyone can sign up, and invitation codes also work.',
      ),
      RegistrationMode.openWithoutInvites: (
        'Open without invites',
        'Anyone can sign up; invitations are off.',
      ),
    };

    for (final mode in RegistrationMode.values) {
      // When
      final texts = (mode.label, mode.description);

      // Then
      expect(texts, expected[mode], reason: mode.name);
    }
  });

  test('GivenHeimdallsModes_WhenDescribed_ThenNoScopeOrOwnerIsMentioned', () {
    // Given — Heimdall has no scope and no owners; its administrators are
    // added by System Admins or join by invitation.
    const expected = <RegistrationMode, String>{
      RegistrationMode.closed: 'Only System Admins add administrators.',
      RegistrationMode.inviteOnly:
          'Administrators join with an invitation code.',
    };

    for (final mode in RegistrationMode.heimdallModes) {
      // When
      final description = mode.heimdallDescription;

      // Then
      expect(description, expected[mode], reason: mode.name);
    }
  });

  test('GivenHeimdall_WhenItsModesAreListed_ThenOnlyClosedAndInviteOnly', () {
    // Given / When
    const modes = RegistrationMode.heimdallModes;

    // Then
    expect(modes, <RegistrationMode>[
      RegistrationMode.closed,
      RegistrationMode.inviteOnly,
    ]);
  });
}
