import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/network/envelope.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/invitation_list_controller.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/late_answer.dart';

class _MockRegistrationInvitationRepository extends Mock
    implements RegistrationInvitationRepository {}

const _scope = ScopeTarget('s1');

final _ada = RegistrationInvitation(
  id: 'i1',
  email: 'ada@example.com',
  status: InvitationStatus.pending,
  createdAt: DateTime.utc(2026, 12, 1, 9),
  expiresAt: DateTime.utc(2026, 12, 8, 9),
  invitedByName: 'Grace Hopper',
);

final _adaUsed = RegistrationInvitation(
  id: 'i1',
  email: 'ada@example.com',
  status: InvitationStatus.used,
  createdAt: DateTime.utc(2026, 12, 1, 9),
  expiresAt: DateTime.utc(2026, 12, 8, 9),
  usedAt: DateTime.utc(2026, 12, 2, 9),
  invitedByName: 'Grace Hopper',
);

Page<RegistrationInvitation> _page({
  List<RegistrationInvitation>? items,
  int pageNumber = 1,
  int totalPages = 1,
}) {
  final list = items ?? <RegistrationInvitation>[_ada];

  return Page<RegistrationInvitation>(
    items: list,
    pageNumber: pageNumber,
    pageSize: 20,
    totalItems: list.length,
    totalPages: totalPages,
  );
}

void main() {
  late _MockRegistrationInvitationRepository repository;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(_scope);
  });

  InvitationListController controllerUnderTest({
    InvitationTarget target = _scope,
  }) {
    container = ProviderContainer(
      overrides: <Override>[
        registrationInvitationRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    return container.read(invitationListControllerProvider(target).notifier);
  }

  InvitationListState currentState({InvitationTarget target = _scope}) =>
      container.read(invitationListControllerProvider(target));

  void answerListWith(Result<Page<RegistrationInvitation>> result) {
    when(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer((_) async => result);
  }

  void verifyListCalls(int count) => verify(
    () => repository.list(
      any(),
      status: any(named: 'status'),
      pageNumber: any(named: 'pageNumber'),
      pageSize: any(named: 'pageSize'),
    ),
  ).called(count);

  setUp(() {
    repository = _MockRegistrationInvitationRepository();
  });

  test('GivenAScopeTarget_WhenLoaded_ThenItsFirstPageIsShown', () async {
    // Given
    answerListWith(Success<Page<RegistrationInvitation>>(_page()));
    final controller = controllerUnderTest();

    // When
    await controller.load();

    // Then
    final state = currentState() as InvitationListLoaded;
    expect(state.page.items, <RegistrationInvitation>[_ada]);
    expect(state.query.status, isNull);
    verify(() => repository.list(_scope, pageNumber: 1)).called(1);
  });

  test(
    'GivenHeimdallAsTheTarget_WhenLoaded_ThenItsInvitationsAreRead',
    () async {
      // Given
      answerListWith(Success<Page<RegistrationInvitation>>(_page()));
      final controller = controllerUnderTest(target: const HeimdallTarget());

      // When
      await controller.load();

      // Then
      expect(
        currentState(target: const HeimdallTarget()),
        isA<InvitationListLoaded>(),
      );
      verify(() => repository.list(const HeimdallTarget(), pageNumber: 1))
          .called(1);
    },
  );

  test(
    'GivenALaterPage_WhenAStatusIsChosen_ThenPageOneIsReadWithThatStatus',
    () async {
      // Given
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 3)),
      );
      final controller = controllerUnderTest();
      await controller.goToPage(2);

      // When
      await controller.setStatus(InvitationStatus.used);

      // Then
      final state = currentState() as InvitationListLoaded;
      expect(state.query.status, InvitationStatus.used);
      expect(state.query.pageNumber, 1);
      verify(
        () => repository.list(
          _scope,
          status: InvitationStatus.used,
          pageNumber: 1,
        ),
      ).called(1);
    },
  );

  test('GivenAStatusFilter_WhenAllIsChosen_ThenNoStatusIsAsked', () async {
    // Given
    answerListWith(Success<Page<RegistrationInvitation>>(_page()));
    final controller = controllerUnderTest();
    await controller.setStatus(InvitationStatus.revoked);
    clearInteractions(repository);

    // When
    await controller.setStatus(null);

    // Then
    expect(currentState().query.status, isNull);
    verify(() => repository.list(_scope, pageNumber: 1)).called(1);
  });

  test(
    'GivenAStatusFilter_WhenAnotherPageIsAsked_ThenTheFilterIsKept',
    () async {
      // Given
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 3)),
      );
      final controller = controllerUnderTest();
      await controller.setStatus(InvitationStatus.pending);

      // When
      await controller.goToPage(2);

      // Then
      expect(currentState().query.pageNumber, 2);
      verify(
        () => repository.list(
          _scope,
          status: InvitationStatus.pending,
          pageNumber: 2,
        ),
      ).called(1);
    },
  );

  test('GivenAFailedList_WhenItEnds_ThenTheFilterIsKept', () async {
    // Given — AF-42l
    answerListWith(
      const FailureResult<Page<RegistrationInvitation>>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    final controller = controllerUnderTest();

    // When
    await controller.setStatus(InvitationStatus.expired);

    // Then
    final state = currentState() as InvitationListFailed;
    expect(state.query.status, InvitationStatus.expired);
  });

  test(
    'GivenALaterPageAndAFilter_WhenReloaded_ThenPageOneIsReadWithTheFilter',
    () async {
      // Given — Task 7's send reloads the list, whose newest rows are first.
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 3)),
      );
      final controller = controllerUnderTest();
      await controller.setStatus(InvitationStatus.pending);
      await controller.goToPage(3);
      clearInteractions(repository);

      // When
      await controller.reload();

      // Then
      verify(
        () => repository.list(
          _scope,
          status: InvitationStatus.pending,
          pageNumber: 1,
        ),
      ).called(1);
    },
  );

  test(
    'GivenAPendingInvitation_WhenRevoked_ThenTheListReloadsWithANotice',
    () async {
      // Given
      answerListWith(Success<Page<RegistrationInvitation>>(_page()));
      when(() => repository.revoke(_scope, 'i1'))
          .thenAnswer((_) async => const Success<void>(null));
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.revoke(_ada);

      // Then
      final state = currentState() as InvitationListLoaded;
      expect(state.notice, 'Invitation revoked.');
      expect(state.revokeFailure, isNull);
      expect(state.busy, isFalse);
      verify(() => repository.revoke(_scope, 'i1')).called(1);
      verifyListCalls(2);
    },
  );

  test(
    'GivenAConflictOnRevoke_WhenRevoked_ThenTheMessageShowsAndTheListReloads',
    () async {
      // Given — AF-42h: the invitation was used meanwhile.
      var calls = 0;
      when(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer((_) async {
        calls++;

        return Success<Page<RegistrationInvitation>>(
          _page(items: <RegistrationInvitation>[calls == 1 ? _ada : _adaUsed]),
        );
      });
      when(() => repository.revoke(_scope, 'i1')).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(
            kind: FailureKind.conflict,
            errors: <String>['This invitation is no longer pending.'],
          ),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.revoke(_ada);

      // Then
      final state = currentState() as InvitationListLoaded;
      expect(state.revokeFailure!.errors, <String>[
        'This invitation is no longer pending.',
      ]);
      expect(state.notice, isNull);
      expect(state.page.items.single.status, InvitationStatus.used);
      expect(state.busy, isFalse);
    },
  );

  test(
    'GivenAMissingInvitation_WhenRevoked_ThenTheMessageShowsAndTheListReloads',
    () async {
      // Given — AF-42i
      answerListWith(Success<Page<RegistrationInvitation>>(_page()));
      when(() => repository.revoke(_scope, 'i1')).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(
            kind: FailureKind.notFound,
            errors: <String>['Invitation not found.'],
          ),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.revoke(_ada);

      // Then
      final state = currentState() as InvitationListLoaded;
      expect(state.revokeFailure!.errors, <String>['Invitation not found.']);
      verifyListCalls(2);
    },
  );

  test(
    'GivenARefusedRevoke_WhenRevoked_ThenTheFailureShowsAndTheListIsKept',
    () async {
      // Given
      answerListWith(Success<Page<RegistrationInvitation>>(_page()));
      when(() => repository.revoke(_scope, 'i1')).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
      );
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await controller.revoke(_ada);

      // Then
      final state = currentState() as InvitationListLoaded;
      expect(state.revokeFailure, isNotNull);
      expect(state.busy, isFalse);
      expect(state.page.items, <RegistrationInvitation>[_ada]);
      verifyListCalls(1);
    },
  );

  test(
    'GivenARevokeInFlight_WhenAnotherOrAPageIsAsked_ThenNothingMoreIsSent',
    () async {
      // Given
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 2)),
      );
      final revoked = Completer<Result<void>>();
      when(() => repository.revoke(_scope, any()))
          .thenAnswer((_) => revoked.future);
      final controller = controllerUnderTest();
      await controller.load();
      clearInteractions(repository);
      final first = controller.revoke(_ada);

      // When
      final second = controller.revoke(
        RegistrationInvitation(
          id: 'i2',
          email: 'grace@example.com',
          status: InvitationStatus.pending,
          createdAt: DateTime.utc(2026, 12, 1),
          expiresAt: DateTime.utc(2026, 12, 8),
        ),
      );
      final paged = controller.goToPage(2);
      final filtered = controller.setStatus(InvitationStatus.used);
      await pumpEventQueue();

      // Then
      expect((currentState() as InvitationListLoaded).busy, isTrue);
      verify(() => repository.revoke(_scope, 'i1')).called(1);
      verifyNever(() => repository.revoke(_scope, 'i2'));
      verifyNever(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      );
      revoked.complete(const Success<void>(null));
      await Future.wait(<Future<void>>[first, second, paged, filtered]);
      final state = currentState() as InvitationListLoaded;
      expect(state.busy, isFalse);
      expect(state.notice, 'Invitation revoked.');
      verify(() => repository.list(_scope, pageNumber: 1)).called(1);
    },
  );

  test(
    'GivenARevokeInFlight_WhenReloaded_ThenPageOneIsReadAfterTheRevoke',
    () async {
      // Given — a send lands while a revoke is out.
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 2)),
      );
      final revoked = Completer<Result<void>>();
      when(() => repository.revoke(_scope, 'i1'))
          .thenAnswer((_) => revoked.future);
      final controller = controllerUnderTest();
      await controller.goToPage(2);
      clearInteractions(repository);
      final revoking = controller.revoke(_ada);

      // When
      final reloading = controller.reload();
      await pumpEventQueue();

      // Then — nothing is read until the revoke is answered, and then page 1.
      verifyNever(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      );
      revoked.complete(const Success<void>(null));
      await Future.wait(<Future<void>>[revoking, reloading]);
      verify(() => repository.list(_scope, pageNumber: 1)).called(1);
      expect(
        (currentState() as InvitationListLoaded).notice,
        'Invitation revoked.',
      );
    },
  );

  test(
    'GivenARevokeInFlight_WhenReloadedAndTheRevokeFails_ThenPageOneIsStillRead',
    () async {
      // Given — a send lands while a revoke is out, and the revoke then fails
      // with neither a 409 nor a 404.
      answerListWith(
        Success<Page<RegistrationInvitation>>(_page(totalPages: 2)),
      );
      final revoked = Completer<Result<void>>();
      when(() => repository.revoke(_scope, 'i1'))
          .thenAnswer((_) => revoked.future);
      final controller = controllerUnderTest();
      await controller.goToPage(2);
      clearInteractions(repository);
      final revoking = controller.revoke(_ada);

      // When
      final reloading = controller.reload();
      await pumpEventQueue();
      revoked.complete(
        const FailureResult<void>(
          Failure(kind: FailureKind.server, errors: <String>['Try later.']),
        ),
      );
      await Future.wait(<Future<void>>[revoking, reloading]);

      // Then — page 1 is read, the refusal shows over it, and the reload is
      // not left waiting to hijack the next revoke.
      verify(() => repository.list(_scope, pageNumber: 1)).called(1);
      final state = currentState() as InvitationListLoaded;
      expect(state.query.pageNumber, 1);
      expect(state.revokeFailure!.errors, <String>['Try later.']);
      expect(state.notice, isNull);
      expect(state.busy, isFalse);

      when(() => repository.revoke(_scope, 'i1'))
          .thenAnswer((_) async => const Success<void>(null));
      await controller.goToPage(2);
      clearInteractions(repository);
      await controller.revoke(_ada);
      verify(() => repository.list(_scope, pageNumber: 2)).called(1);
      verifyNever(() => repository.list(_scope, pageNumber: 1));
    },
  );

  test(
    'GivenARevokeInFlight_WhenTheSessionResets_ThenNothingFollows',
    () async {
      // Given
      answerListWith(Success<Page<RegistrationInvitation>>(_page()));
      final answer = Completer<Result<void>>();
      when(() => repository.revoke(_scope, 'i1'))
          .thenAnswer((_) => answer.future);
      final controller = controllerUnderTest();
      await controller.load();

      // When
      await answerAfterReset(
        container,
        invitationListControllerProvider(_scope),
        reset: invitationListControllerProvider,
        start: () => controller.revoke(_ada),
        answer: () => answer.complete(const Success<void>(null)),
      );

      // Then
      expect(currentState(), isA<InvitationListLoading>());
    },
  );
}
