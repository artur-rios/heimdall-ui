import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_sign_in_settings_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/home_stale_spy.dart';
import '../../../support/late_answer.dart';

class _MockScopeRepository extends Mock implements ScopeRepository {}

const _acme = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  selfRegistrationEnabled: true,
  registrationMode: RegistrationMode.openWithoutInvites,
  defaultLegalBasis: 2,
  privacyNoticeUri: 'https://acme.example/privacy',
  emailVerificationUrl: 'https://acme.example/verify-email',
);

/// What an older API's Google Sign-In endpoint answers: no self-registration
/// or mode, and no privacy settings.
const _toggledOn = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  googleSignInEnabled: true,
  emailVerificationUrl: 'https://acme.example/verify-email',
);

const _deleted = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  isDeleted: true,
);

const _refused = Failure(
  kind: FailureKind.forbidden,
  errors: <String>['You do not own this scope.'],
);

void main() {
  late _MockScopeRepository repository;
  late ProviderContainer container;

  ScopeSignInSettingsController controllerUnderTest() {
    container = ProviderContainer(
      overrides: <Override>[
        staleSpyOverride(),
        scopeRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    return container.read(
      scopeSignInSettingsControllerProvider('scope-1').notifier,
    );
  }

  SignInSettingsState currentState() =>
      container.read(scopeSignInSettingsControllerProvider('scope-1'));

  SignInSettingsLoaded loaded() => currentState() as SignInSettingsLoaded;

  void answerGetWith(Result<Scope> result) {
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerGoogleWith(Result<Scope> result) {
    when(
      () => repository.setGoogleSignIn(
        id: any(named: 'id'),
        enabled: any(named: 'enabled'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerModeWith(Result<Scope> result) {
    when(
      () => repository.setRegistrationMode(
        id: any(named: 'id'),
        mode: any(named: 'mode'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerLinksWith(Result<Scope> result) {
    when(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUpAll(() {
    registerFallbackValue(RegistrationMode.closed);
  });

  setUp(() {
    repository = _MockScopeRepository();
  });

  test('GivenAScope_WhenLoaded_ThenItsSettingsAreShown', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect(loaded().scope.selfRegistrationEnabled, isTrue);
  });

  // AF-31a
  test('GivenAMissingScope_WhenLoaded_ThenStateIsNotFound', () async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect((currentState() as SignInSettingsUnavailable).isNotFound, isTrue);
  });

  // AF-31b
  test('GivenADeletedScope_WhenLoaded_ThenItIsReadOnly', () async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect(loaded().isReadOnly, isTrue);
  });

  test('GivenADeletedScope_WhenTheModeIsSet_ThenNoRequestIsMade', () async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.inviteOnly);

    // Then
    verifyNever(
      () => repository.setRegistrationMode(
        id: any(named: 'id'),
        mode: any(named: 'mode'),
      ),
    );
  });

  test('GivenGoogleOff_WhenTurnedOn_ThenSignUpAndPrivacyAreKept', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_toggledOn));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setGoogleSignIn(true);

    // Then
    final scope = loaded().scope;
    expect(scope.googleSignInEnabled, isTrue);
    expect(scope.selfRegistrationEnabled, isTrue);
    expect(scope.registrationMode, RegistrationMode.openWithoutInvites);
    expect(scope.defaultLegalBasis, 2);
    expect(scope.privacyNoticeUri, 'https://acme.example/privacy');
    expect(staleMarksOf(container), 1);
  });

  test(
    'GivenAnOpenScope_WhenClosed_ThenTheApiIsAskedAndTheAnswerIsMerged',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerModeWith(
        const Success<Scope>(
          Scope(id: 'scope-1', name: 'Acme', description: 'The first tenant'),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.setRegistrationMode(RegistrationMode.closed);

      // Then
      verify(
        () => repository.setRegistrationMode(
          id: 'scope-1',
          mode: RegistrationMode.closed,
        ),
      ).called(1);
      expect(loaded().scope.registrationMode, RegistrationMode.closed);
      expect(loaded().scope.selfRegistrationEnabled, isFalse);
      expect(loaded().scope.privacyNoticeUri, 'https://acme.example/privacy');
      expect(loaded().scope.defaultLegalBasis, 2);
      expect(loaded().isBusy, isFalse);
      expect(staleMarksOf(container), 1);
    },
  );

  test('GivenAMode_WhenSet_ThenTheConfirmedModeIsShown', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerModeWith(
      const Success<Scope>(
        Scope(
          id: 'scope-1',
          name: 'Acme',
          description: 'The first tenant',
          registrationMode: RegistrationMode.inviteOnly,
        ),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.inviteOnly);

    // Then
    expect(loaded().scope.registrationMode, RegistrationMode.inviteOnly);
    expect(loaded().registrationModeFailure, isNull);
  });

  // AF-41c / AF-41e
  test(
    'GivenARefusedMode_WhenSet_ThenTheFailureIsKeptAndTheModeIsUnchanged',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerModeWith(const FailureResult<Scope>(_refused));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.setRegistrationMode(RegistrationMode.closed);

      // Then
      expect(
        loaded().scope.registrationMode,
        RegistrationMode.openWithoutInvites,
      );
      expect(loaded().registrationModeFailure, same(_refused));
      expect(loaded().googleSignInFailure, isNull);
      expect(staleMarksOf(container), 0);
    },
  );

  test(
    'GivenARefusedMode_WhenSetAgainSuccessfully_ThenTheFailureClears',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerModeWith(const FailureResult<Scope>(_refused));
      final controller = controllerUnderTest();
      await controller.load();
      await controller.setRegistrationMode(RegistrationMode.closed);
      answerModeWith(const Success<Scope>(_acme));

      // When
      await controller.setRegistrationMode(RegistrationMode.inviteOnly);

      // Then
      expect(loaded().registrationModeFailure, isNull);
    },
  );

  // AF-41c — a 409 means the scope moved under the user: it is read again so
  // the switches show the truth, and the API's message stays.
  test(
    'GivenAConflict_WhenTheModeIsSet_ThenTheScopeIsReadAgainAndTheFailureKept',
    () async {
      // Given
      const conflict = Failure(
        kind: FailureKind.conflict,
        errors: <String>[
          'Turn off Google sign-in before closing registration.',
        ],
      );
      const googleTurnedOnElsewhere = Scope(
        id: 'scope-1',
        name: 'Acme',
        description: 'The first tenant',
        googleSignInEnabled: true,
        selfRegistrationEnabled: true,
        registrationMode: RegistrationMode.openWithoutInvites,
        defaultLegalBasis: 2,
        privacyNoticeUri: 'https://acme.example/privacy',
        emailVerificationUrl: 'https://acme.example/verify-email',
      );
      final reads = <Result<Scope>>[
        const Success<Scope>(_acme),
        const Success<Scope>(googleTurnedOnElsewhere),
      ];
      when(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer((_) async => reads.removeAt(0));
      answerModeWith(const FailureResult<Scope>(conflict));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.setRegistrationMode(RegistrationMode.closed);

      // Then
      expect(loaded().scope, same(googleTurnedOnElsewhere));
      expect(loaded().registrationModeFailure, same(conflict));
      expect(loaded().isBusy, isFalse);
    },
  );

  test('GivenAConflict_WhenGoogleIsTurnedOn_ThenTheScopeIsReadAgainAndTheFailureKept', () async {
    // Given
    const conflict = Failure(
      kind: FailureKind.conflict,
      errors: <String>[
        "Open the scope's registration before enabling Google sign-in.",
      ],
    );
    const closedElsewhere = Scope(
      id: 'scope-1',
      name: 'Acme',
      description: 'The first tenant',
      emailVerificationUrl: 'https://acme.example/verify-email',
    );
    final reads = <Result<Scope>>[
      const Success<Scope>(_acme),
      const Success<Scope>(closedElsewhere),
    ];
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => reads.removeAt(0));
    answerGoogleWith(const FailureResult<Scope>(conflict));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setGoogleSignIn(true);

    // Then
    expect(loaded().scope, same(closedElsewhere));
    expect(loaded().googleSignInFailure, same(conflict));
  });

  test('GivenAConflictAndAnUnreadableScope_WhenTheModeIsSet_ThenTheKnownScopeStays', () async {
    // Given
    const conflict = Failure(
      kind: FailureKind.conflict,
      errors: <String>['Turn off Google sign-in before closing registration.'],
    );
    final reads = <Result<Scope>>[
      const Success<Scope>(_acme),
      const FailureResult<Scope>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    ];
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => reads.removeAt(0));
    answerModeWith(const FailureResult<Scope>(conflict));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.closed);

    // Then
    expect(loaded().scope, same(_acme));
    expect(loaded().registrationModeFailure, same(conflict));
  });

  test('GivenARefusalThatIsNotAConflict_WhenTheModeIsSet_ThenTheScopeIsNotReadAgain', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerModeWith(const FailureResult<Scope>(_refused));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.setRegistrationMode(RegistrationMode.closed);

    // Then
    verify(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).called(1);
  });

  // A sign-out while the conflict's re-read is outstanding: the previous
  // session's scope must not land in the reset state.
  test(
    'GivenAConflictReReadInFlight_WhenTheSessionResets_ThenTheAnswerIsDropped',
    () async {
      // Given
      const conflict = Failure(
        kind: FailureKind.conflict,
        errors: <String>[
          'Turn off Google sign-in before closing registration.',
        ],
      );
      final reread = Completer<Result<Scope>>();
      var readsSoFar = 0;
      when(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer(
        (_) => readsSoFar++ == 0
            ? Future<Result<Scope>>.value(const Success<Scope>(_acme))
            : reread.future,
      );
      answerModeWith(const FailureResult<Scope>(conflict));
      final controller = controllerUnderTest();
      await controller.load();

      final subscription = container.listen<SignInSettingsState>(
        scopeSignInSettingsControllerProvider('scope-1'),
        (_, _) {},
      );
      addTearDown(subscription.close);
      final pending = controller.setRegistrationMode(RegistrationMode.closed);
      // Let the 409 land, so the re-read is the request outstanding.
      await pumpEventQueue();
      expect(readsSoFar, 2);

      // When
      container.invalidate(scopeSignInSettingsControllerProvider);
      container.read(scopeSignInSettingsControllerProvider('scope-1'));
      reread.complete(const Success<Scope>(_acme));
      await pending;

      // Then
      expect(currentState(), isA<SignInSettingsLoading>());
    },
  );

  test('GivenARequestInFlight_WhenAnotherIsAsked_ThenOnlyOneIsSent', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final pending = Completer<Result<Scope>>();
    when(
      () => repository.setRegistrationMode(
        id: any(named: 'id'),
        mode: any(named: 'mode'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = controllerUnderTest();
    await controller.load();

    // When
    final first = controller.setRegistrationMode(RegistrationMode.closed);
    await controller.setGoogleSignIn(true);
    pending.complete(const Success<Scope>(_acme));
    await first;

    // Then
    verifyNever(
      () => repository.setGoogleSignIn(
        id: any(named: 'id'),
        enabled: any(named: 'enabled'),
      ),
    );
  });

  test('GivenChangedLinks_WhenSaved_ThenAllThreeAreSentTrimmed', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.saveEmailLinks(
      emailVerificationUrl: '  https://acme.example/verify-email  ',
      passwordResetUrl: ' https://acme.example/password-reset ',
      registrationInvitationUrl: '  https://acme.example/join ',
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: 'https://acme.example/password-reset',
        registrationInvitationUrl: 'https://acme.example/join',
      ),
    ).called(1);
    expect(loaded().linksSaved, isTrue);
  });

  // FR-RG-06: the invitation link alone is a change worth sending.
  test(
    'GivenOnlyTheInvitationLinkChanged_WhenSaved_ThenTheRequestIsMade',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerLinksWith(const Success<Scope>(_acme));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.saveEmailLinks(
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: null,
        registrationInvitationUrl: 'https://acme.example/join',
      );

      // Then
      verify(
        () => repository.setEmailLinks(
          id: 'scope-1',
          emailVerificationUrl: 'https://acme.example/verify-email',
          passwordResetUrl: null,
          registrationInvitationUrl: 'https://acme.example/join',
        ),
      ).called(1);
    },
  );

  // The API replaces all three links at once: an emptied invitation link is a
  // clear, sent as null.
  test('GivenAnEmptiedInvitationLink_WhenSaved_ThenItIsSentAsNull', () async {
    // Given
    const withInvitationLink = Scope(
      id: 'scope-1',
      name: 'Acme',
      description: 'The first tenant',
      emailVerificationUrl: 'https://acme.example/verify-email',
      registrationInvitationUrl: 'https://acme.example/join',
    );
    answerGetWith(const Success<Scope>(withInvitationLink));
    answerLinksWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.saveEmailLinks(
      emailVerificationUrl: 'https://acme.example/verify-email',
      passwordResetUrl: null,
      registrationInvitationUrl: '  ',
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: null,
        registrationInvitationUrl: null,
      ),
    ).called(1);
  });

  test('GivenAnEmptiedLink_WhenSaved_ThenItIsSentAsNull', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.saveEmailLinks(
      emailVerificationUrl: '   ',
      passwordResetUrl: null,
      registrationInvitationUrl: null,
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: null,
        passwordResetUrl: null,
        registrationInvitationUrl: null,
      ),
    ).called(1);
  });

  test('GivenUnchangedLinks_WhenSaved_ThenNoRequestIsMade', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.saveEmailLinks(
      emailVerificationUrl: ' https://acme.example/verify-email ',
      passwordResetUrl: '   ',
      registrationInvitationUrl: null,
    );

    // Then
    verifyNever(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
      ),
    );
  });

  // AF-31d
  test('GivenRefusedLinks_WhenSaved_ThenApiErrorsAreKept', () async {
    // Given
    const refusal = Failure(
      kind: FailureKind.validation,
      errors: <String>['The email link must be an absolute URL.'],
    );
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const FailureResult<Scope>(refusal));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.saveEmailLinks(
      emailVerificationUrl: 'https://other.example/verify',
      passwordResetUrl: null,
      registrationInvitationUrl: null,
    );

    // Then
    expect(loaded().linksFailure, same(refusal));
    expect(
      loaded().scope.emailVerificationUrl,
      'https://acme.example/verify-email',
    );
    expect(loaded().linksSaved, isFalse);
    expect(staleMarksOf(container), 0);
  });

  test(
    'GivenAStaleLinksFailure_WhenLinksAreBackToSaved_ThenItClears',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerLinksWith(
        const FailureResult<Scope>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();
      await controller.saveEmailLinks(
        emailVerificationUrl: 'https://other.example/verify',
        passwordResetUrl: null,
        registrationInvitationUrl: null,
      );
      expect(loaded().linksFailure, isNotNull);

      // When
      await controller.saveEmailLinks(
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: null,
        registrationInvitationUrl: null,
      );

      // Then
      expect(loaded().linksFailure, isNull);
      expect(loaded().linksSaved, isFalse);
    },
  );

  test('GivenSavedLinks_WhenAcknowledged_ThenTheNoticeClears', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();
    await controller.saveEmailLinks(
      emailVerificationUrl: null,
      passwordResetUrl: null,
      registrationInvitationUrl: null,
    );

    // When
    controller.acknowledgeLinks();

    // Then
    expect(loaded().linksSaved, isFalse);
    expect(loaded().linksFailure, isNull);
  });

  // A sign-out resets the settings while their read is in flight, and the
  // late answer, the previous session's settings, must not land in the reset
  // state.
  test(
    'GivenALoadInFlight_WhenTheSessionResets_ThenTheAnswerIsDropped',
    () async {
      // Given
      final answer = Completer<Result<Scope>>();
      when(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer((_) => answer.future);
      final controller = controllerUnderTest();

      // When
      await answerAfterReset(
        container,
        scopeSignInSettingsControllerProvider('scope-1'),
        reset: scopeSignInSettingsControllerProvider,
        start: controller.load,
        answer: () => answer.complete(const Success<Scope>(_acme)),
      );

      // Then
      expect(currentState(), isA<SignInSettingsLoading>());
    },
  );

  // The same for a change of setting answered after the reset.
  test(
    'GivenAWriteInFlight_WhenTheSessionResets_ThenTheAnswerIsDropped',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      final answer = Completer<Result<Scope>>();
      when(
        () => repository.setGoogleSignIn(
          id: any(named: 'id'),
          enabled: any(named: 'enabled'),
        ),
      ).thenAnswer((_) => answer.future);
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await answerAfterReset(
        container,
        scopeSignInSettingsControllerProvider('scope-1'),
        reset: scopeSignInSettingsControllerProvider,
        start: () => controller.setGoogleSignIn(true),
        answer: () => answer.complete(const Success<Scope>(_toggledOn)),
      );

      // Then
      expect(currentState(), isA<SignInSettingsLoading>());
    },
  );
}
