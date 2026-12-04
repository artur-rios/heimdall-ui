import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../../../shared/paging/list_state.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../domain/waiting_list_entry.dart';
import '../domain/waiting_list_repository.dart';

/// What the waiting-list tab is asking the API for.
class WaitingListQuery {
  const WaitingListQuery({
    this.confirmed = true,
    this.invited,
    this.pageNumber = 1,
  });

  /// The confirmed entries, or the unconfirmed ones.
  final bool confirmed;

  /// Only the entries a customer invitation was (true) or wasn't (false) sent
  /// to; every entry when `null`.
  final bool? invited;

  final int pageNumber;
}

/// How far the waiting-list tab has got.
sealed class WaitingListState
    implements ListState<WaitingListQuery, WaitingListEntry> {
  const WaitingListState(this.query);

  @override
  final WaitingListQuery query;
}

/// The first page is on its way.
final class WaitingListLoading extends WaitingListState
    implements ListLoading<WaitingListQuery, WaitingListEntry> {
  const WaitingListLoading(super.query);
}

/// A page is on screen.
final class WaitingListLoaded extends WaitingListState
    implements ListLoaded<WaitingListQuery, WaitingListEntry> {
  const WaitingListLoaded(
    super.query,
    this.page, {
    this.busy = false,
    this.notice,
    this.removeFailures = const <String, Failure>{},
  });

  @override
  final Page<WaitingListEntry> page;

  @override
  final bool busy;

  /// How many entries the last removal took off, once it is done.
  final String? notice;

  /// What the API said to each removal it refused, by the entry's address.
  final Map<String, Failure> removeFailures;
}

/// The request failed; the query that failed is kept for the retry.
final class WaitingListFailed extends WaitingListState
    implements ListFailed<WaitingListQuery, WaitingListEntry> {
  const WaitingListFailed(super.query, this.failure);

  @override
  final Failure failure;
}

final NotifierProvider<WaitingListController, WaitingListState>
waitingListControllerProvider =
    NotifierProvider<WaitingListController, WaitingListState>(
      WaitingListController.new,
    );

/// UI-46 — the waiting list as a System Admin reads it: confirmed or
/// unconfirmed entries, oldest first, and removing a selection of them.
class WaitingListController
    extends
        PagedListController<
          WaitingListQuery,
          WaitingListEntry,
          WaitingListState
        > {
  /// From the first DELETE until the reload after the last. Paging and the
  /// filter are held meanwhile, so none can overtake the reload.
  bool _removing = false;

  WaitingListRepository get _repository =>
      ref.read(waitingListRepositoryProvider);

  @override
  WaitingListState build() {
    _removing = false;

    return super.build();
  }

  @override
  Future<void> load() async {
    if (!_removing) {
      await super.load();
    }
  }

  @override
  Future<void> goToPage(int pageNumber) async {
    if (!_removing) {
      await super.goToPage(pageNumber);
    }
  }

  /// Confirmed entries, or unconfirmed ones, from page 1.
  Future<void> setConfirmed(bool confirmed) async {
    if (!_removing) {
      await request(
        WaitingListQuery(confirmed: confirmed, invited: state.query.invited),
      );
    }
  }

  /// Only the entries not yet invited when [invited] is false, every entry
  /// when it is `null`, from page 1 (UC-72).
  Future<void> setInvited(bool? invited) async {
    if (!_removing) {
      await request(
        WaitingListQuery(confirmed: state.query.confirmed, invited: invited),
      );
    }
  }

  /// Removes each of [entries] in turn, then reads the page again. One
  /// refused — gone meanwhile, say — does not stop the others; each refusal
  /// is kept by its address. A call during a removal sends nothing.
  Future<void> removeAll(List<WaitingListEntry> entries) async {
    if (_removing || entries.isEmpty) {
      return;
    }

    final epoch = this.epoch;
    _removing = true;

    try {
      if (state case final WaitingListLoaded loaded) {
        state = WaitingListLoaded(loaded.query, loaded.page, busy: true);
      }

      final failures = <String, Failure>{};

      for (final entry in entries) {
        if (await _repository.remove(entry.id) case FailureResult(
          :final failure,
        )) {
          failures[entry.email] = failure;
        }

        if (!isCurrent(epoch)) {
          return;
        }
      }

      await request(latest);

      if (!isCurrent(epoch)) {
        return;
      }

      final removed = entries.length - failures.length;

      if (state case final WaitingListLoaded loaded) {
        state = WaitingListLoaded(
          loaded.query,
          loaded.page,
          notice: removed == 0
              ? null
              : removed == 1
              ? '1 entry removed.'
              : '$removed entries removed.',
          removeFailures: failures,
        );
      }
    } finally {
      if (isCurrent(epoch)) {
        _removing = false;
      }
    }
  }

  @override
  WaitingListQuery get initialQuery => const WaitingListQuery();

  @override
  int pageNumberOf(WaitingListQuery query) => query.pageNumber;

  @override
  WaitingListQuery withPageNumber(WaitingListQuery query, int pageNumber) =>
      WaitingListQuery(
        confirmed: query.confirmed,
        invited: query.invited,
        pageNumber: pageNumber,
      );

  @override
  Future<Result<Page<WaitingListEntry>>> fetch(WaitingListQuery query) =>
      _repository.list(
        page: query.pageNumber,
        pageSize: 20,
        confirmed: query.confirmed,
        invited: query.invited,
      );

  @override
  WaitingListState loadingState(WaitingListQuery query) =>
      WaitingListLoading(query);

  @override
  WaitingListState loadedState(
    WaitingListQuery query,
    Page<WaitingListEntry> page, {
    bool busy = false,
  }) => WaitingListLoaded(query, page, busy: busy);

  @override
  WaitingListState failedState(WaitingListQuery query, Failure failure) =>
      WaitingListFailed(query, failure);
}
