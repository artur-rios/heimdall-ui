import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/network/envelope.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_entry.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/waiting_list/presentation/waiting_list_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

final _ada = WaitingListEntry(
  id: 'e1',
  email: 'ada@example.com',
  joinedAt: DateTime.utc(2026, 11, 1, 9),
  confirmedAt: DateTime.utc(2026, 11, 1, 9, 5),
);

final _grace = WaitingListEntry(
  id: 'e2',
  email: 'grace@example.com',
  joinedAt: DateTime.utc(2026, 11, 2, 9),
  confirmedAt: DateTime.utc(2026, 11, 2, 9, 5),
);

Page<WaitingListEntry> _page(List<WaitingListEntry> items) =>
    Page<WaitingListEntry>(
      items: items,
      pageNumber: 1,
      pageSize: 20,
      totalItems: items.length,
      totalPages: 1,
    );

void main() {
  late _MockWaitingListRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _MockWaitingListRepository();
    container = ProviderContainer(
      overrides: <Override>[
        waitingListRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    when(
      () => repository.list(
        page: any(named: 'page'),
        pageSize: any(named: 'pageSize'),
        confirmed: any(named: 'confirmed'),
      ),
    ).thenAnswer(
      (_) async => Success<Page<WaitingListEntry>>(
        _page(<WaitingListEntry>[_ada, _grace]),
      ),
    );
  });

  WaitingListController controller() =>
      container.read(waitingListControllerProvider.notifier);

  WaitingListState state() => container.read(waitingListControllerProvider);

  test(
    'GivenNothingChosen_WhenLoaded_ThenTheConfirmedEntriesAreListed',
    () async {
      // When
      await controller().load();

      // Then
      verify(() => repository.list(page: 1, pageSize: 20, confirmed: true))
          .called(1);
      expect((state() as WaitingListLoaded).page.items, <WaitingListEntry>[
        _ada,
        _grace,
      ]);
    },
  );

  test('GivenUnconfirmedChosen_WhenSet_ThenPageOneOfThoseIsRead', () async {
    // When
    await controller().setConfirmed(false);

    // Then
    verify(() => repository.list(page: 1, pageSize: 20, confirmed: false))
        .called(1);
    expect(state().query.confirmed, isFalse);
  });

  test(
    'GivenTwoEntries_WhenRemoved_ThenEachIsRemovedAndTheListReadAgain',
    () async {
      // Given
      when(() => repository.remove(any()))
          .thenAnswer((_) async => const Success<void>(null));
      await controller().load();

      // When
      await controller().removeAll(<WaitingListEntry>[_ada, _grace]);

      // Then
      verify(() => repository.remove('e1')).called(1);
      verify(() => repository.remove('e2')).called(1);
      verify(() => repository.list(page: 1, pageSize: 20, confirmed: true))
          .called(2);
      final loaded = state() as WaitingListLoaded;
      expect(loaded.notice, '2 entries removed.');
      expect(loaded.removeFailures, isEmpty);
    },
  );

  test(
    'GivenOneRemovalRefused_WhenRemoved_ThenItsFailureIsKeptByAddress',
    () async {
      // Given
      const refused = Failure(
        kind: FailureKind.notFound,
        errors: <String>['Waiting-list entry not found.'],
      );
      when(() => repository.remove('e1'))
          .thenAnswer((_) async => const Success<void>(null));
      when(() => repository.remove('e2'))
          .thenAnswer((_) async => const FailureResult<void>(refused));
      await controller().load();

      // When
      await controller().removeAll(<WaitingListEntry>[_ada, _grace]);

      // Then
      final loaded = state() as WaitingListLoaded;
      expect(loaded.notice, '1 entry removed.');
      expect(loaded.removeFailures, <String, Failure>{
        'grace@example.com': refused,
      });
    },
  );
}
