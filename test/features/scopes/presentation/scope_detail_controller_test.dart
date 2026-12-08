import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/my_customer_account.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_detail_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/home_stale_spy.dart';
import '../../../support/late_answer.dart';

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockAccounts extends Mock implements CustomerAccountRepository {}

CustomerAccount _accountWith(int scopes) => CustomerAccount(
  id: 'a1',
  status: CustomerAccountStatus.active,
  maxScopes: 1,
  maxUsers: 10,
  scopes: scopes,
  users: 0,
  complimentary: false,
  createdAt: DateTime.utc(2026, 12, 1),
);

const _acme = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  ownerIds: <String>['person-1'],
);

const _withPrivacySettings = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  defaultLegalBasis: 2,
  privacyNoticeUri: 'https://acme.example/privacy',
);

const _deleted = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  isDeleted: true,
);

void main() {
  late _MockScopeRepository repository;
  late _MockAccounts accounts;
  late ProviderContainer container;

  ScopeDetailController controllerUnderTest() {
    container = ProviderContainer(
      overrides: <Override>[
        staleSpyOverride(),
        scopeRepositoryProvider.overrideWithValue(repository),
        customerAccountRepositoryProvider.overrideWithValue(accounts),
      ],
    );
    addTearDown(container.dispose);

    return container.read(scopeDetailControllerProvider('scope-1').notifier);
  }

  ScopeDetailState currentState() =>
      container.read(scopeDetailControllerProvider('scope-1'));

  void answerGetWith(Result<Scope> result) {
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerDeleteWith(Result<void> result) {
    when(() => repository.delete(any())).thenAnswer((_) async => result);
  }

  void answerHardDeleteWith(Result<void> result) {
    when(() => repository.hardDelete(any())).thenAnswer((_) async => result);
  }

  void answerUpdateWith(Result<Scope> result) {
    when(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUp(() {
    repository = _MockScopeRepository();
    accounts = _MockAccounts();
  });

  test('GivenAScope_WhenLoaded_ThenTheRecordIsShown', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect((currentState() as ScopeDetailLoaded).scope.name, 'Acme');
  });

  test('GivenAScope_WhenLoaded_ThenTheIdentifierIsRead', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    verify(() => repository.getById('scope-1')).called(1);
  });

  // AF-12a — no such scope.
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
    expect((currentState() as ScopeDetailUnavailable).isNotFound, isTrue);
  });

  // AF-12b — the scope is not this caller's.
  test('GivenAForbiddenScope_WhenLoaded_ThenStateIsForbidden', () async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.forbidden, errors: <String>[]),
      ),
    );
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect((currentState() as ScopeDetailUnavailable).isForbidden, isTrue);
  });

  test('GivenAChangedName_WhenSaved_ThenTheNewValuesAreSent', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme Ltd', description: 'The first tenant'),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.save(name: 'Acme Ltd', description: 'The first tenant');

    // Then
    verify(
      () => repository.update(
        id: 'scope-1',
        name: 'Acme Ltd',
        description: 'The first tenant',
        defaultLegalBasis: null,
        privacyNoticeUri: null,
      ),
    ).called(1);
    expect(staleMarksOf(container), 1);
  });

  // The API replaces the privacy settings on every update, so an edit that
  // left them out would clear them.
  test(
    'GivenAScopeWithPrivacySettings_WhenSaved_ThenTheyAreSentBackUnchanged',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_withPrivacySettings));
      answerUpdateWith(const Success<Scope>(_withPrivacySettings));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.save(name: 'Acme Ltd', description: 'The first tenant');

      // Then
      verify(
        () => repository.update(
          id: 'scope-1',
          name: 'Acme Ltd',
          description: 'The first tenant',
          defaultLegalBasis: 2,
          privacyNoticeUri: 'https://acme.example/privacy',
        ),
      ).called(1);
    },
  );

  // AF-12c — a refusal keeps the record and carries the API's own errors.
  test('GivenARejectedUpdate_WhenSaved_ThenApiErrorsAreKept', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['A scope with that name already exists.'],
        ),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.save(name: 'Globex', description: 'The first tenant');

    // Then
    final state = currentState() as ScopeDetailLoaded;
    expect(state.saveFailure?.errors, <String>[
      'A scope with that name already exists.',
    ]);
    expect(state.scope.name, 'Acme');
    expect(staleMarksOf(container), 0);
  });

  // AF-12d — a deleted scope is read-only.
  test('GivenADeletedScope_WhenLoaded_ThenItIsReadOnly', () async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    expect((currentState() as ScopeDetailLoaded).isReadOnly, isTrue);
  });

  test('GivenADeletedScope_WhenSaved_ThenNoRequestIsMade', () async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));
    answerUpdateWith(const Success<Scope>(_deleted));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.save(name: 'Anything', description: 'Anything');

    // Then
    verifyNever(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    );
  });

  // AF-12e — saving with nothing changed is a no-op.
  test('GivenNoChange_WhenSaved_ThenNoRequestIsMade', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.save(name: 'Acme', description: 'The first tenant');

    // Then
    verifyNever(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    );
  });

  test('GivenASavedScope_WhenAcknowledged_ThenTheNoticeClears', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme Ltd', description: 'The first tenant'),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();
    await controller.save(name: 'Acme Ltd', description: 'The first tenant');

    // When
    controller.acknowledgeSave();

    // Then
    expect((currentState() as ScopeDetailLoaded).saved, isFalse);
  });

  test('GivenATransportFailure_WhenLoaded_ThenStateIsUnavailable', () async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    final state = currentState() as ScopeDetailUnavailable;
    expect(state.isNotFound, isFalse);
    expect(state.isForbidden, isFalse);
  });

  test('GivenAnOpenScope_WhenDeleted_ThenTheScopeIsDeleted', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(const Success<void>(null));
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.delete();

    // Then
    verify(() => repository.delete('scope-1')).called(1);
    expect(currentState(), isA<ScopeDeleted>());

    // And whether Home was told
    expect(staleMarksOf(container), 1);
  });

  test(
    'GivenAnOpenScope_WhenDeletedPermanently_ThenTheHardEndpointIsUsed',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerHardDeleteWith(const Success<void>(null));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.deletePermanently();

      // Then
      verify(() => repository.hardDelete('scope-1')).called(1);
    },
  );

  // AF-13b — the API refused, and the scope stays open.
  test('GivenARefusedDeletion_WhenDeleted_ThenTheScopeStaysOpen', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(
      const FailureResult<void>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['The scope still holds users.'],
        ),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.delete();

    // Then
    final state = currentState() as ScopeDetailLoaded;
    expect(state.deleteFailure?.errors, <String>[
      'The scope still holds users.',
    ]);

    // And whether Home was told
    expect(staleMarksOf(container), 0);
  });

  // AF-13d — already deleted is the outcome that was asked for.
  test('GivenAnAlreadyDeletedScope_WhenDeleted_ThenItCountsAsDone', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(
      const FailureResult<void>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );
    final controller = controllerUnderTest();
    await controller.load();

    // When
    await controller.delete();

    // Then
    expect(currentState(), isA<ScopeDeleted>());
  });

  test(
    'GivenAnAlreadyDeletedScope_WhenDeleted_ThenTheBannerReadsAgain',
    () async {
      // Given
      when(() => accounts.mine())
          .thenAnswer((_) async => Success<CustomerAccount>(_accountWith(2)));
      answerGetWith(const Success<Scope>(_acme));
      answerDeleteWith(
        const FailureResult<void>(
          Failure(kind: FailureKind.notFound, errors: <String>[]),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();
      await container.read(myCustomerAccountProvider.future);
      when(() => accounts.mine())
          .thenAnswer((_) async => Success<CustomerAccount>(_accountWith(1)));

      // When
      await controller.delete();

      // Then
      expect(
        (await container.read(myCustomerAccountProvider.future))
            ?.overScopeLimit,
        isFalse,
      );
    },
  );

  test('GivenADeletionInFlight_WhenAskedAgain_ThenOnlyOneIsSent', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final pending = Completer<Result<void>>();
    when(() => repository.delete(any())).thenAnswer((_) => pending.future);
    final controller = controllerUnderTest();
    await controller.load();

    // When
    final first = controller.delete();
    final second = controller.delete();
    pending.complete(const Success<void>(null));
    await Future.wait<void>(<Future<void>>[first, second]);

    // Then
    verify(() => repository.delete('scope-1')).called(1);
  });

  // A reread must not replace a command that is still on its way: its
  // `deleting` guard would be lost and its answer would overwrite the reread.
  test(
    'GivenADeletionInFlight_WhenLoaded_ThenTheDeletionIsLeftAlone',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      final pending = Completer<Result<void>>();
      when(() => repository.delete(any())).thenAnswer((_) => pending.future);
      final controller = controllerUnderTest();
      await controller.load();
      final deleting = controller.delete();

      // When
      await controller.load();

      // Then
      expect((currentState() as ScopeDetailLoaded).deleting, isTrue);
      verify(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).called(1);
      pending.complete(const Success<void>(null));
      await deleting;
    },
  );

  test('GivenASaveInFlight_WhenLoaded_ThenTheSaveIsLeftAlone', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final pending = Completer<Result<Scope>>();
    when(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = controllerUnderTest();
    await controller.load();
    final saving = controller.save(
      name: 'Acme 2',
      description: 'The first tenant',
    );

    // When
    await controller.load();

    // Then
    expect((currentState() as ScopeDetailLoaded).saving, isTrue);
    verify(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).called(1);
    pending.complete(const Success<Scope>(_acme));
    await saving;
  });

  // A sign-out resets the page while its read is in flight, and the late
  // answer must not land in the reset state.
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
        scopeDetailControllerProvider('scope-1'),
        reset: scopeDetailControllerProvider,
        start: controller.load,
        answer: () => answer.complete(const Success<Scope>(_acme)),
      );

      // Then
      expect(currentState(), isA<ScopeDetailLoading>());
    },
  );

  /// Holds every read after the first until [held] is completed.
  Completer<Result<Scope>> holdTheNextRead() {
    final held = Completer<Result<Scope>>();
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) => held.future);

    return held;
  }

  void holdSaves(Completer<Result<Scope>> pending) {
    when(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    ).thenAnswer((_) => pending.future);
  }

  const renamed = Scope(id: 'scope-1', name: 'Acme Ltd', description: '');

  // #156 — back from one of the scope's screens, the record stays on screen
  // while it is read again, as a listing keeps its rows.
  test(
    'GivenAShownScope_WhenRefreshed_ThenItStaysShownUntilTheAnswer',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      final controller = controllerUnderTest();
      await controller.load();
      final held = holdTheNextRead();

      // When
      final refreshing = controller.refresh();

      // Then
      expect((currentState() as ScopeDetailLoaded).scope, _acme);
      held.complete(const Success<Scope>(renamed));
      await refreshing;
      expect((currentState() as ScopeDetailLoaded).scope, renamed);
    },
  );

  test('GivenNothingShown_WhenRefreshed_ThenItIsLoaded', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final controller = controllerUnderTest();

    // When
    await controller.refresh();

    // Then
    expect((currentState() as ScopeDetailLoaded).scope, _acme);
  });

  test('GivenASaveInFlight_WhenRefreshed_ThenNothingIsRead', () async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    final pending = Completer<Result<Scope>>();
    holdSaves(pending);
    final controller = controllerUnderTest();
    await controller.load();
    final saving = controller.save(name: 'Acme 2', description: '');

    // When
    await controller.refresh();

    // Then
    expect((currentState() as ScopeDetailLoaded).saving, isTrue);
    verify(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).called(1);
    pending.complete(const Success<Scope>(_acme));
    await saving;
  });

  // A save started while the reread was out owns the state when it lands.
  test(
    'GivenASaveStartedMidRefresh_WhenTheReadAnswers_ThenItIsDropped',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      final pending = Completer<Result<Scope>>();
      holdSaves(pending);
      final controller = controllerUnderTest();
      await controller.load();
      final held = holdTheNextRead();
      final refreshing = controller.refresh();
      final saving = controller.save(name: 'Acme 2', description: '');

      // When
      held.complete(const Success<Scope>(renamed));
      await refreshing;

      // Then
      final state = currentState() as ScopeDetailLoaded;
      expect(state.saving, isTrue);
      expect(state.scope, _acme);
      pending.complete(const Success<Scope>(_acme));
      await saving;
    },
  );

  test(
    'GivenARefreshInFlight_WhenTheSessionResets_ThenTheAnswerIsDropped',
    () async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      final controller = controllerUnderTest();
      await controller.load();
      final held = holdTheNextRead();

      // When
      await answerAfterReset(
        container,
        scopeDetailControllerProvider('scope-1'),
        reset: scopeDetailControllerProvider,
        start: controller.refresh,
        answer: () => held.complete(const Success<Scope>(renamed)),
      );

      // Then
      expect(currentState(), isA<ScopeDetailLoading>());
    },
  );

  test(
    'GivenAnOverLimitBanner_WhenAScopeIsDeleted_ThenTheBannerReadsAgain',
    () async {
      // Given
      when(() => accounts.mine())
          .thenAnswer((_) async => Success<CustomerAccount>(_accountWith(2)));
      answerGetWith(const Success<Scope>(_acme));
      answerDeleteWith(const Success<void>(null));
      final controller = controllerUnderTest();
      await controller.load();
      expect(
        (await container.read(myCustomerAccountProvider.future))
            ?.overScopeLimit,
        isTrue,
      );
      when(() => accounts.mine())
          .thenAnswer((_) async => Success<CustomerAccount>(_accountWith(1)));

      // When
      await controller.delete();

      // Then
      expect(
        (await container.read(myCustomerAccountProvider.future))
            ?.overScopeLimit,
        isFalse,
      );
    },
  );
}
