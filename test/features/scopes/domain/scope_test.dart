import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';

const _known = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  selfRegistrationEnabled: true,
  registrationMode: RegistrationMode.openWithInvites,
  defaultLegalBasis: 2,
  privacyNoticeUri: 'https://acme.example/privacy',
  emailVerificationUrl: 'https://acme.example/verify-email',
);

const _fromToggle = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  googleSignInEnabled: true,
  emailVerificationUrl: 'https://acme.example/verify-email',
  registrationInvitationUrl: 'https://acme.example/join',
);

const _knownBilled = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'd',
  customerAccountId: 'account-1',
  customerAccountFrozen: true,
  customerAccountSuspended: true,
);

const _answerWithoutAccount = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'd',
);

void _expectAccountKept(Scope merged) {
  expect(merged.customerAccountId, 'account-1');
  expect(merged.customerAccountFrozen, isTrue);
  expect(merged.customerAccountSuspended, isTrue);
}

void main() {
  test(
    'GivenAnAnswerWithoutAccount_WhenMergedForPrivacy_ThenAccountIsKept',
    () {
      _expectAccountKept(
        _answerWithoutAccount.withPrivacySettingsOf(_knownBilled),
      );
    },
  );

  test('GivenAnAnswerWithoutAccount_WhenMergedForSignUp_ThenAccountIsKept', () {
    _expectAccountKept(
      _answerWithoutAccount.withSelfRegistrationOf(_knownBilled),
    );
  });

  test('GivenAnAnswerWithoutAccount_WhenMergedInChain_ThenAccountIsKept', () {
    _expectAccountKept(
      _answerWithoutAccount
          .withPrivacySettingsOf(_knownBilled)
          .withSelfRegistrationOf(_knownBilled),
    );
  });

  test('GivenATogglesAnswer_WhenMergedWithTheKnownScope_ThenPrivacyIsKept', () {
    // Given / When
    final merged = _fromToggle.withPrivacySettingsOf(_known);

    // Then
    expect(merged.defaultLegalBasis, 2);
    expect(merged.privacyNoticeUri, 'https://acme.example/privacy');
    expect(merged.googleSignInEnabled, isTrue);
    expect(merged.emailVerificationUrl, 'https://acme.example/verify-email');
  });

  test('GivenATogglesAnswer_WhenMergedWithTheKnownScope_ThenSignUpIsKept', () {
    // Given / When
    final merged = _fromToggle.withSelfRegistrationOf(_known);

    // Then
    expect(merged.selfRegistrationEnabled, isTrue);
    expect(merged.googleSignInEnabled, isTrue);
  });

  test(
    'GivenAnAnswer_WhenMergedForPrivacy_ThenItsModeAndInvitationLinkAreKept',
    () {
      // Given
      const answer = Scope(
        id: 'scope-1',
        name: 'Acme',
        description: 'The first tenant',
        registrationMode: RegistrationMode.inviteOnly,
        registrationInvitationUrl: 'https://acme.example/join',
      );

      // When
      final merged = answer.withPrivacySettingsOf(_known);

      // Then
      expect(merged.registrationMode, RegistrationMode.inviteOnly);
      expect(merged.registrationInvitationUrl, 'https://acme.example/join');
    },
  );

  test('GivenATogglesAnswer_WhenMergedForSignUp_ThenTheKnownModeIsKept', () {
    // Given / When
    final merged = _fromToggle.withSelfRegistrationOf(_known);

    // Then
    expect(merged.registrationMode, RegistrationMode.openWithInvites);
    expect(merged.registrationInvitationUrl, 'https://acme.example/join');
  });

  test('GivenEitherLink_WhenAsked_ThenTheLinksAreCustom', () {
    // Given / When / Then
    expect(_known.hasCustomEmailLinks, isTrue);
    expect(
      const Scope(id: 'x', name: 'x', description: '').hasCustomEmailLinks,
      isFalse,
    );
  });

  // FR-RG-06: the invitation link is the third of the scope's email links.
  test('GivenOnlyAnInvitationLink_WhenAsked_ThenTheLinksAreCustom', () {
    // Given
    const scope = Scope(
      id: 'x',
      name: 'x',
      description: '',
      registrationInvitationUrl: 'https://acme.example/join',
    );

    // When
    final custom = scope.hasCustomEmailLinks;

    // Then
    expect(custom, isTrue);
  });

  test('GivenASuspendedAccount_WhenAsked_ThenTheScopeRefusesChanges', () {
    // Given
    const suspended = Scope(
      id: 'scope-1',
      name: 'Acme',
      description: '',
      customerAccountSuspended: true,
    );
    const active = Scope(id: 'scope-1', name: 'Acme', description: '');

    // Then
    expect(suspended.acceptsChanges, isFalse);
    expect(active.acceptsChanges, isTrue);
  });
}
