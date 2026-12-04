import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/network/envelope.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/send_invitations_controller.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/late_answer.dart';

class _MockRegistrationInvitationRepository extends Mock
    implements RegistrationInvitationRepository {}

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockSystemSettingsRepository extends Mock
    implements SystemSettingsRepository {}

const _scope = ScopeTarget('s1');

final _sentToAda = InvitationSendResult(
  email: 'ada@example.com',
  outcome: InvitationSendOutcome.sent,
  expiresAt: DateTime.utc(2026, 12, 9, 9),
);

const _graceRegistered = InvitationSendResult(
  email: 'grace@example.com',
  outcome: InvitationSendOutcome.alreadyRegistered,
);

const _notAccepting = Failure(
  kind: FailureKind.conflict,
  errors: <String>["Registration here doesn't accept invitations."],
);

const _rateLimited = Failure(
  kind: FailureKind.rateLimited,
  errors: <String>['Too many invitations. Slow down.'],
  retryAfter: Duration(seconds: 30),
);

void main() {
  late _MockRegistrationInvitationRepository repository;
  late _MockScopeRepository scopes;
  late _MockSystemSettingsRepository settings;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(_scope);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(InvitationKind.customer);
    registerFallbackValue(DateTime.utc(2026));
  });

  setUp(() {
    repository = _MockRegistrationInvitationRepository();
    scopes = _MockScopeRepository();
    settings = _MockSystemSettingsRepository();
    when(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer(
      (_) async => const Success<Page<RegistrationInvitation>>(
        Page<RegistrationInvitation>(
          items: <RegistrationInvitation>[],
          pageNumber: 1,
          pageSize: 20,
          totalItems: 0,
          totalPages: 1,
        ),
      ),
    );
    when(
      () => scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async =>
          const Success<Scope>(Scope(id: 's1', name: 'Acme', description: '')),
    );
    when(() => settings.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.closed));
  });

  SendInvitationsController controllerUnderTest({
    InvitationTarget target = _scope,
  }) {
    container = ProviderContainer(
      overrides: <Override>[
        registrationInvitationRepositoryProvider.overrideWithValue(repository),
        scopeRepositoryProvider.overrideWithValue(scopes),
        systemSettingsRepositoryProvider.overrideWithValue(settings),
      ],
    );
    addTearDown(container.dispose);

    return container.read(sendInvitationsControllerProvider(target).notifier);
  }

  SendInvitationsState currentState({InvitationTarget target = _scope}) =>
      container.read(sendInvitationsControllerProvider(target));

  void answerSendWith(Result<List<InvitationSendResult>> result) {
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
      ),
    ).thenAnswer((_) async => result);
  }

  test('GivenNothingSent_WhenBuilt_ThenItIsIdle', () {
    // Given
    controllerUnderTest();

    // When
    final state = currentState();

    // Then
    expect(state.sending, isFalse);
    expect(state.results, isNull);
    expect(state.failure, isNull);
  });

  test(
    'GivenAddresses_WhenSent_ThenTheRepositoryGetsThemAndTheResultsAreKept',
    () async {
      // Given
      answerSendWith(
        Success<List<InvitationSendResult>>(<InvitationSendResult>[
          _sentToAda,
          _graceRegistered,
        ]),
      );
      final controller = controllerUnderTest();

      // When
      await controller.send(
        emails: <String>['ada@example.com', 'grace@example.com'],
        lifetime: const Duration(days: 14),
      );

      // Then
      verify(
        () => repository.send(
          _scope,
          emails: <String>['ada@example.com', 'grace@example.com'],
          lifetime: const Duration(days: 14),
        ),
      ).called(1);
      final state = currentState();
      expect(state.sending, isFalse);
      expect(state.failure, isNull);
      expect(state.results, <InvitationSendResult>[
        _sentToAda,
        _graceRegistered,
      ]);
    },
  );

  test('GivenAtLeastOneSent_WhenSent_ThenTheListReloads', () async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[
        _graceRegistered,
        _sentToAda,
      ]),
    );
    final controller = controllerUnderTest();

    // When
    await controller.send(
      emails: <String>['grace@example.com', 'ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    verify(() => repository.list(_scope, pageNumber: 1)).called(1);
  });

  test('GivenNoneSent_WhenSent_ThenTheListIsNotReloaded', () async {
    // Given
    answerSendWith(
      const Success<List<InvitationSendResult>>(<InvitationSendResult>[
        _graceRegistered,
        InvitationSendResult(
          email: 'alan@example.com',
          outcome: InvitationSendOutcome.coolingDown,
        ),
      ]),
    );
    final controller = controllerUnderTest();

    // When
    await controller.send(
      emails: <String>['grace@example.com', 'alan@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    verifyNever(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    );
  });

  test('GivenASendInFlight_WhenSentAgain_ThenOneRequestIsSent', () async {
    // Given
    final answer = Completer<Result<List<InvitationSendResult>>>();
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
      ),
    ).thenAnswer((_) => answer.future);
    final controller = controllerUnderTest();
    final first = controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );
    expect(currentState().sending, isTrue);

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );
    answer.complete(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await first;

    // Then
    verify(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
      ),
    ).called(1);
  });

  test('GivenAScopeNoLongerAcceptingInvitations_WhenSent_ThenTheConflictShowsAndTheModeIsReadAgain', () async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(_notAccepting),
    );
    final controller = controllerUnderTest();

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    final state = currentState();
    expect(state.failure, same(_notAccepting));
    expect(state.results, isNull);
    verify(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).called(1);
    verifyNever(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    );
  });

  test(
    'GivenHeimdallNoLongerAcceptingInvitations_WhenSent_ThenItsModeIsReadAgain',
    () async {
      // Given
      answerSendWith(
        const FailureResult<List<InvitationSendResult>>(_notAccepting),
      );
      final controller = controllerUnderTest(target: const HeimdallTarget());

      // When
      await controller.send(
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
      );

      // Then
      expect(
        currentState(target: const HeimdallTarget()).failure,
        same(_notAccepting),
      );
      verify(() => settings.registrationMode()).called(1);
    },
  );

  test('GivenGrowthUntilADate_WhenSent_ThenTheGrantIsPassed', () async {
    // Given
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
        kind: any(named: 'kind'),
        complimentaryPlan: any(named: 'complimentaryPlan'),
        complimentaryUntil: any(named: 'complimentaryUntil'),
      ),
    ).thenAnswer(
      (_) async => Success<List<InvitationSendResult>>(<InvitationSendResult>[
        _sentToAda,
      ]),
    );
    final controller = controllerUnderTest(target: const HeimdallTarget());

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
      kind: InvitationKind.customer,
      complimentaryPlan: 'growth',
      complimentaryUntil: DateTime.utc(2027, 1, 31),
    );

    // Then
    verify(
      () => repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
        kind: InvitationKind.customer,
        complimentaryPlan: 'growth',
        complimentaryUntil: DateTime.utc(2027, 1, 31),
      ),
    ).called(1);
  });

  test('GivenARateLimit_WhenSent_ThenTheFailureIsKept', () async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(_rateLimited),
    );
    final controller = controllerUnderTest();

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    final state = currentState();
    expect(state.failure, same(_rateLimited));
    expect(state.results, isNull);
    expect(state.sending, isFalse);
    verifyNever(
      () => scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
    );
  });

  test('GivenResults_WhenSentAgain_ThenTheEarlierOnesAreDropped', () async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    final controller = controllerUnderTest();
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(_rateLimited),
    );

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    expect(currentState().results, isNull);
    expect(currentState().failure, same(_rateLimited));
  });

  test('GivenResults_WhenCleared_ThenItIsIdleAgain', () async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    final controller = controllerUnderTest();
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // When
    controller.clear();

    // Then
    expect(currentState().results, isNull);
    expect(currentState().failure, isNull);
  });

  test('GivenASendInFlight_WhenCleared_ThenItKeepsSending', () async {
    // Given
    final answer = Completer<Result<List<InvitationSendResult>>>();
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
      ),
    ).thenAnswer((_) => answer.future);
    final controller = controllerUnderTest();
    final pending = controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // When
    controller.clear();

    // Then
    expect(currentState().sending, isTrue);
    answer.complete(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pending;
    expect(currentState().results, <InvitationSendResult>[_sentToAda]);
  });

  test(
    'GivenASessionReset_WhenTheSendIsAnsweredLate_ThenItIsDropped',
    () async {
      // Given
      final answer = Completer<Result<List<InvitationSendResult>>>();
      when(
        () => repository.send(
          any(),
          emails: any(named: 'emails'),
          lifetime: any(named: 'lifetime'),
        ),
      ).thenAnswer((_) => answer.future);
      final controller = controllerUnderTest();

      // When
      await answerAfterReset<SendInvitationsState>(
        container,
        sendInvitationsControllerProvider(_scope),
        reset: sendInvitationsControllerProvider,
        start: () => controller.send(
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
        ),
        answer: () => answer.complete(
          Success<List<InvitationSendResult>>(<InvitationSendResult>[
            _sentToAda,
          ]),
        ),
      );

      // Then
      expect(currentState().results, isNull);
      expect(currentState().sending, isFalse);
      verifyNever(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      );
    },
  );

  test(
    'GivenARateLimitWithAWait_WhenSentAgain_ThenNothingIsSentUntilItEnds',
    () async {
      // Given
      answerSendWith(
        const FailureResult<List<InvitationSendResult>>(_rateLimited),
      );
      final controller = controllerUnderTest();
      await controller.send(
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
      );

      // When
      await controller.send(
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
      );

      // Then
      expect(currentState().paused, isTrue);
      expect(currentState().failure, same(_rateLimited));
      verify(
        () => repository.send(
          any(),
          emails: any(named: 'emails'),
          lifetime: any(named: 'lifetime'),
        ),
      ).called(1);
    },
  );

  test('GivenAPause_WhenCleared_ThenThePauseAndItsReasonStay', () async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(_rateLimited),
    );
    final controller = controllerUnderTest();
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // When
    controller.clear();

    // Then
    expect(currentState().paused, isTrue);
    expect(currentState().failure, same(_rateLimited));
  });

  test('GivenARateLimitWithoutAWait_WhenSent_ThenNothingIsPaused', () async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(
        Failure(kind: FailureKind.rateLimited, errors: <String>['Slow down.']),
      ),
    );
    final controller = controllerUnderTest();

    // When
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );

    // Then
    expect(currentState().paused, isFalse);
  });

  test('GivenAShortWait_WhenItEnds_ThenSendingIsOfferedAgain', () async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(
        Failure(
          kind: FailureKind.rateLimited,
          errors: <String>['Slow down.'],
          retryAfter: Duration(milliseconds: 1),
        ),
      ),
    );
    final controller = controllerUnderTest();
    final subscription = container.listen(
      sendInvitationsControllerProvider(_scope),
      (_, _) {},
    );
    addTearDown(subscription.close);
    await controller.send(
      emails: <String>['ada@example.com'],
      lifetime: const Duration(days: 7),
    );
    expect(currentState().paused, isTrue);

    // When
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Then
    expect(currentState().paused, isFalse);
    expect(currentState().failure, isNotNull);
  });
}
