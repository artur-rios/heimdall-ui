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

const _suspended = Scope(
  id: 's1',
  name: 'Acme',
  description: '',
  customerAccountSuspended: true,
);

void main() {
  late _MockScopeRepository repository;
  late ProviderContainer container;

  void answerWith(Result<Scope> result) {
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => result);
  }

  int fetches() => verify(
    () =>
        repository.getById(any(), includeDeleted: any(named: 'includeDeleted')),
  ).callCount;

  setUp(() {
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
      answerWith(const Success<Scope>(_suspended));
      await container.read(scopeDetailControllerProvider('s1').notifier).load();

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
