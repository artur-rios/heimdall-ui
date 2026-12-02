import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/auth/presentation/sign_up_controller.dart';
import 'package:heimdall_ui/features/auth/presentation/sign_up_form.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const String _scopeId = '6f1d3a00-0000-0000-0000-0000000000aa';

const SignUpInput _input = SignUpInput(
  name: 'Ada',
  email: 'ada@example.com',
  password: 'long-enough',
  invitationCode: 'abcd efgh-jkmn-pqrs',
);

void main() {
  late _MockAuthRepository repository;

  Future<ProviderContainer> container() => sessionContainer(
    overrides: <Override>[
      authRepositoryProvider.overrideWithValue(repository),
      scopeSourceProvider.overrideWithValue(const FixedScopeSource(_scopeId)),
    ],
  );

  void answerModeWith(Result<RegistrationMode> result, {String? scopeId}) {
    when(() => repository.registrationMode(scopeId: scopeId))
        .thenAnswer((_) async => result);
  }

  void answerRegisterWith(Result<void> result) {
    when(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUp(() {
    repository = _MockAuthRepository();
  });

  test('GivenTwoTargetsForOneScope_WhenCompared_ThenTheyAreEqual', () {
    // Given
    const first = SignUpTarget.scope(_scopeId);
    const second = SignUpTarget.scope(_scopeId);

    // When
    final equal = first == second && first.hashCode == second.hashCode;

    // Then
    expect(equal, isTrue);
    expect(first == SignUpTarget.heimdall, isFalse);
    expect(first.scopeId, _scopeId);
    expect(SignUpTarget.heimdall.scopeId, isNull);
  });

  for (final mode in <RegistrationMode>[
    RegistrationMode.inviteOnly,
    RegistrationMode.openWithInvites,
  ]) {
    test('GivenAModeAcceptingInvitations_WhenOpened_ThenTheFormIsOpen '
        '${mode.name}', () async {
      // Given
      answerModeWith(Success<RegistrationMode>(mode), scopeId: _scopeId);
      final app = await container();
      const target = SignUpTarget.scope(_scopeId);

      // When
      await app.read(signUpControllerProvider(target).notifier).open();

      // Then
      expect(
        app.read(signUpControllerProvider(target)).availability,
        SignUpAvailability.open,
      );
    });
  }

  // AF-43a — a mode taking no invitations offers no form.
  for (final mode in <RegistrationMode>[
    RegistrationMode.closed,
    RegistrationMode.openWithoutInvites,
  ]) {
    test('GivenAModeRefusingInvitations_WhenOpened_ThenItIsUnavailable '
        '${mode.name}', () async {
      // Given
      answerModeWith(Success<RegistrationMode>(mode), scopeId: _scopeId);
      final app = await container();
      const target = SignUpTarget.scope(_scopeId);

      // When
      await app.read(signUpControllerProvider(target).notifier).open();

      // Then
      expect(
        app.read(signUpControllerProvider(target)).availability,
        SignUpAvailability.unavailable,
      );
    });
  }

  test('GivenAnUnreadableMode_WhenOpened_ThenTheFailureIsKept', () async {
    // Given
    const failure = Failure(kind: FailureKind.network, errors: <String>[]);
    answerModeWith(
      const FailureResult<RegistrationMode>(failure),
      scopeId: _scopeId,
    );
    final app = await container();
    const target = SignUpTarget.scope(_scopeId);

    // When
    await app.read(signUpControllerProvider(target).notifier).open();

    // Then
    final state = app.read(signUpControllerProvider(target));
    expect(state.availability, SignUpAvailability.unreadable);
    expect(state.modeFailure, failure);
  });

  // UI-44 — Heimdall's own mode is the one with no scope.
  test('GivenHeimdall_WhenOpened_ThenHeimdallsModeIsRead', () async {
    // Given
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );
    final app = await container();

    // When
    await app
        .read(signUpControllerProvider(SignUpTarget.heimdall).notifier)
        .open();

    // Then
    verify(() => repository.registrationMode()).called(1);
    expect(
      app.read(signUpControllerProvider(SignUpTarget.heimdall)).availability,
      SignUpAvailability.open,
    );
  });

  // An answer to an earlier opening is not the page's answer now.
  test(
    'GivenAnEarlierOpening_WhenItsAnswerArrivesLate_ThenItIsDropped',
    () async {
      // Given
      final earlier = Completer<Result<RegistrationMode>>();
      var calls = 0;
      when(() => repository.registrationMode(scopeId: _scopeId)).thenAnswer((
        _,
      ) {
        calls++;

        return calls == 1
            ? earlier.future
            : Future<Result<RegistrationMode>>.value(
                const Success<RegistrationMode>(RegistrationMode.inviteOnly),
              );
      });
      final app = await container();
      const target = SignUpTarget.scope(_scopeId);
      final controller = app.read(signUpControllerProvider(target).notifier);
      final first = controller.open();
      await controller.open();

      // When
      earlier.complete(
        const Success<RegistrationMode>(RegistrationMode.closed),
      );
      await first;

      // Then
      expect(
        app.read(signUpControllerProvider(target)).availability,
        SignUpAvailability.open,
      );
    },
  );

  test(
    'GivenAScope_WhenACodeIsChecked_ThenItIsAskedTrimmedForTheScope',
    () async {
      // Given
      when(
        () => repository.checkInvitationCode(
          code: any(named: 'code'),
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => const Success<InvitationCodeCheck>(
          InvitationCodeCheck(valid: true),
        ),
      );
      final app = await container();
      const target = SignUpTarget.scope(_scopeId);

      // When
      final check = await app
          .read(signUpControllerProvider(target).notifier)
          .checkCode('  abcd efgh-jkmn-pqrs ');

      // Then
      expect(check?.valid, isTrue);
      verify(
        () => repository.checkInvitationCode(
          code: 'abcd efgh-jkmn-pqrs',
          scopeId: _scopeId,
        ),
      ).called(1);
    },
  );

  // A check that cannot be read says nothing either way; the API decides at
  // submission.
  test('GivenAnUnreadableCheck_WhenACodeIsChecked_ThenNothingIsSaid', () async {
    // Given
    when(
      () => repository.checkInvitationCode(
        code: any(named: 'code'),
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<InvitationCodeCheck>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    final app = await container();

    // When
    final check = await app
        .read(signUpControllerProvider(SignUpTarget.heimdall).notifier)
        .checkCode('ABCD');

    // Then
    expect(check, isNull);
    verify(() => repository.checkInvitationCode(code: 'ABCD')).called(1);
  });

  test('GivenAScope_WhenSubmitted_ThenItRegistersWithTheCodeAsTyped', () async {
    // Given
    answerRegisterWith(const Success<void>(null));
    final app = await container();
    const target = SignUpTarget.scope(_scopeId);

    // When
    await app.read(signUpControllerProvider(target).notifier).submit(_input);

    // Then
    verify(
      () => repository.register(
        name: 'Ada',
        email: 'ada@example.com',
        password: 'long-enough',
        scopeId: _scopeId,
        invitationCode: 'abcd efgh-jkmn-pqrs',
      ),
    ).called(1);
  });

  // UI-44 — the same form creates a System Admin for Heimdall.
  test('GivenHeimdall_WhenSubmitted_ThenAnAdministratorIsRegistered', () async {
    // Given
    when(
      () => repository.registerAdmin(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) async => const Success<void>(null));
    final app = await container();

    // When
    await app
        .read(signUpControllerProvider(SignUpTarget.heimdall).notifier)
        .submit(_input);

    // Then
    verify(
      () => repository.registerAdmin(
        name: 'Ada',
        email: 'ada@example.com',
        password: 'long-enough',
        invitationCode: 'abcd efgh-jkmn-pqrs',
      ),
    ).called(1);
    verifyNever(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    );
  });

  // FR-RG-11 — a second submission while one is in flight sends nothing.
  test(
    'GivenASubmitInFlight_WhenSubmittedAgain_ThenOneRequestIsSent',
    () async {
      // Given
      final pending = Completer<Result<void>>();
      when(
        () => repository.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          scopeId: any(named: 'scopeId'),
          invitationCode: any(named: 'invitationCode'),
        ),
      ).thenAnswer((_) => pending.future);
      final app = await container();
      const target = SignUpTarget.scope(_scopeId);
      final controller = app.read(signUpControllerProvider(target).notifier);
      final first = controller.submit(_input);

      // When
      await controller.submit(_input);
      pending.complete(const Success<void>(null));
      await first;

      // Then
      verify(
        () => repository.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          scopeId: any(named: 'scopeId'),
          invitationCode: any(named: 'invitationCode'),
        ),
      ).called(1);
    },
  );

  // UI-43 step 5 — the sign-in screen is told the account is ready.
  test('GivenAnAcceptedSignUp_WhenSubmitted_ThenTheAccountIsNoted', () async {
    // Given
    answerRegisterWith(const Success<void>(null));
    final app = await container();
    const target = SignUpTarget.scope(_scopeId);

    // When
    await app.read(signUpControllerProvider(target).notifier).submit(_input);

    // Then
    expect(app.read(signUpControllerProvider(target)).created, isTrue);
    final session = app.read(sessionControllerProvider);
    expect((session as Unauthenticated).accountCreated, isTrue);
  });

  test('GivenARefusedSignUp_WhenSubmitted_ThenTheRefusalIsKept', () async {
    // Given
    const refusal = Failure(
      kind: FailureKind.forbidden,
      errors: <String>['This scope accepts registrations by invitation only.'],
    );
    answerRegisterWith(const FailureResult<void>(refusal));
    final app = await container();
    const target = SignUpTarget.scope(_scopeId);

    // When
    await app.read(signUpControllerProvider(target).notifier).submit(_input);

    // Then
    final state = app.read(signUpControllerProvider(target));
    expect(state.failure, refusal);
    expect(state.submitting, isFalse);
    expect(state.created, isFalse);
    final session = app.read(sessionControllerProvider);
    expect((session as Unauthenticated).accountCreated, isFalse);
  });

  // A page opened again starts clean: no earlier refusal, no earlier success.
  test('GivenAnEarlierRefusal_WhenOpenedAgain_ThenItIsForgotten', () async {
    // Given
    answerRegisterWith(
      const FailureResult<void>(
        Failure(kind: FailureKind.conflict, errors: <String>['Taken.']),
      ),
    );
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
      scopeId: _scopeId,
    );
    final app = await container();
    const target = SignUpTarget.scope(_scopeId);
    final controller = app.read(signUpControllerProvider(target).notifier);
    await controller.submit(_input);

    // When
    await controller.open();

    // Then
    expect(app.read(signUpControllerProvider(target)).failure, isNull);
  });
}
