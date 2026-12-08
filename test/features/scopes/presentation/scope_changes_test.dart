import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_changes.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_detail_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockScopeRepository extends Mock implements ScopeRepository {}

const _open = Scope(id: 's1', name: 'Acme', description: '');

const _suspended = Scope(
  id: 's1',
  name: 'Acme',
  description: '',
  customerAccountSuspended: true,
);

void main() {
  late _MockScopeRepository repository;
  late ProviderContainer container;
  var gets = 0;

  void answerWith(Result<Scope> result) {
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async {
      gets++;
      return result;
    });
  }

  int fetches() => gets;

  setUp(() {
    gets = 0;
    repository = _MockScopeRepository();
    container = ProviderContainer(
      overrides: <Override>[
        scopeRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
  });

  test(
    'GivenTheScopeIsLoaded_WhenSuspensionIsRead_ThenNoExtraFetchIsMade',
    () async {
      // Given
      answerWith(const Success<Scope>(_open));
      await container.read(scopeDetailControllerProvider('s1').notifier).load();

      // When
      final suspended = await container.read(
        scopeSuspendedProvider('s1').future,
      );

      // Then
      expect(suspended, isFalse);
      expect(fetches(), 1);
    },
  );

  // A cached "suspended" may predate a payment that restored the account:
  // it is checked with the API, so a stale one never hides the actions.
  test(
    'GivenTheLoadedScopeWasSuspended_WhenTheApiNowSaysOpen_ThenTheCheckIsFalse',
    () async {
      // Given
      answerWith(const Success<Scope>(_suspended));
      await container.read(scopeDetailControllerProvider('s1').notifier).load();
      answerWith(const Success<Scope>(_open));

      // When
      final suspended = await container.read(
        scopeSuspendedProvider('s1').future,
      );

      // Then
      expect(suspended, isFalse);
      expect(fetches(), 2);
    },
  );

  test('GivenTheDetailReloads_WhenSuspensionIsWatched_ThenNothingFlickersOrFetches', () async {
    // Given
    answerWith(const Success<Scope>(_open));
    final controller = container.read(
      scopeDetailControllerProvider('s1').notifier,
    );
    await controller.load();
    final seen = <AsyncValue<bool>>[];
    container.listen(scopeSuspendedProvider('s1'), (_, next) => seen.add(next));
    await container.read(scopeSuspendedProvider('s1').future);
    seen.clear();
    final pending = Completer<Result<Scope>>();
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) {
      gets++;
      return pending.future;
    });

    // When the reload is in flight
    final reload = controller.load();
    await Future<void>.delayed(Duration.zero);

    // Then
    expect(container.read(scopeSuspendedProvider('s1')).value, isFalse);
    expect(seen, isEmpty);
    expect(fetches(), 2);

    pending.complete(const Success<Scope>(_open));
    await reload;
    await Future<void>.delayed(Duration.zero);
    expect(fetches(), 2);
  });

  test(
    'GivenTheScopeIsNotLoaded_WhenSuspensionIsRead_ThenItIsFetchedOnce',
    () async {
      // Given
      answerWith(const Success<Scope>(_suspended));

      // When
      final suspended = await container.read(
        scopeSuspendedProvider('s1').future,
      );

      // Then
      expect(suspended, isTrue);
      expect(fetches(), 1);
    },
  );

  test(
    'GivenTheReadFails_WhenSuspensionIsRead_ThenTheActionsStayOffered',
    () async {
      // Given
      answerWith(
        const FailureResult<Scope>(
          Failure(kind: FailureKind.server, errors: <String>[]),
        ),
      );

      // When
      final suspended = await container.read(
        scopeSuspendedProvider('s1').future,
      );

      // Then
      expect(suspended, isFalse);
    },
  );

  test(
    'GivenTheReadThrows_WhenSuspensionIsRead_ThenTheActionsStayOffered',
    () async {
      // Given
      when(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenThrow(StateError('offline'));

      // When
      final suspended = await container.read(
        scopeSuspendedProvider('s1').future,
      );

      // Then
      expect(suspended, isFalse);
    },
  );
}
