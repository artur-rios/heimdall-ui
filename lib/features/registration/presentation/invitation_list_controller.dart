import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../../../shared/paging/list_state.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../domain/registration_invitation.dart';
import '../domain/registration_invitation_repository.dart';

/// What the listing is currently asking the API for.
class InvitationQuery {
  const InvitationQuery({this.status, this.pageNumber = 1});

  /// Only invitations in this state, or every one when `null` ("All").
  final InvitationStatus? status;
  final int pageNumber;

  /// Whether the listing is narrowed, which tells "nothing sent yet" from
  /// "nothing matched" (AF-42k).
  bool get isFiltered => status != null;
}

/// How far a target's invitation listing has got.
sealed class InvitationListState
    implements ListState<InvitationQuery, RegistrationInvitation> {
  const InvitationListState(this.query);

  @override
  final InvitationQuery query;
}

/// The first page is on its way and the list shows a placeholder.
final class InvitationListLoading extends InvitationListState
    implements ListLoading<InvitationQuery, RegistrationInvitation> {
  const InvitationListLoading(super.query);
}

/// A page is on screen.
final class InvitationListLoaded extends InvitationListState
    implements ListLoaded<InvitationQuery, RegistrationInvitation> {
  const InvitationListLoaded(
    super.query,
    this.page, {
    this.busy = false,
    this.notice,
    this.revokeFailure,
  });

  @override
  final Page<RegistrationInvitation> page;

  @override
  final bool busy;

  /// "Invitation revoked." after a revoke went through.
  final String? notice;

  /// What the API said to a revoke it refused. On a `409` or `404` (AF-42h,
  /// AF-42i) the list has been read again under it, showing the true status;
  /// otherwise the list is the one the revoke was asked from.
  final Failure? revokeFailure;
}

/// AF-42l and AF-42m — the request failed, and the query that failed is kept.
final class InvitationListFailed extends InvitationListState
    implements ListFailed<InvitationQuery, RegistrationInvitation> {
  const InvitationListFailed(super.query, this.failure);

  @override
  final Failure failure;
}

final invitationListControllerProvider =
    NotifierProvider.family<
      InvitationListController,
      InvitationListState,
      InvitationTarget
    >(InvitationListController.new);

/// Owns the invitation listing of one target, a scope's or Heimdall's (UI-42).
/// The family argument is the target.
class InvitationListController
    extends
        PagedListController<
          InvitationQuery,
          RegistrationInvitation,
          InvitationListState
        > {
  InvitationListController(this.arg);

  final InvitationTarget arg;

  /// From the DELETE until the reload after it ends. Every other request is
  /// held meanwhile, so none can overtake the reload and drop its notice.
  bool _revoking = false;

  /// A [reload] was asked during a revoke; the revoke's own reload then reads
  /// the first page, and reads again if one was asked while it was out.
  bool _reloadWanted = false;

  RegistrationInvitationRepository get _repository =>
      ref.read(registrationInvitationRepositoryProvider);

  @override
  InvitationListState build() {
    _revoking = false;
    _reloadWanted = false;

    return super.build();
  }

  /// Ignored during a revoke, which ends in a fresh list anyway: the screen
  /// loads on every visit, and a visit then would drop the revoke's notice.
  @override
  Future<void> load() async {
    if (_revoking) {
      return;
    }

    await super.load();
  }

  /// Ignored during a revoke, as the pager is then disabled.
  @override
  Future<void> goToPage(int pageNumber) async {
    if (_revoking) {
      return;
    }

    await super.goToPage(pageNumber);
  }

  /// A new status reads page 1 with it; `null` is "All". Ignored during a
  /// revoke, as the filter is then disabled.
  Future<void> setStatus(InvitationStatus? status) async {
    if (_revoking) {
      return;
    }

    await request(InvitationQuery(status: status));
  }

  /// Reads the first page again, the filter kept: the newest invitations are
  /// listed first, so that is where one just sent shows. What the send form
  /// calls once at least one address was sent. During a revoke, the revoke's
  /// own reload reads the first page instead.
  Future<void> reload() async {
    if (_revoking) {
      _reloadWanted = true;

      return;
    }

    await request(withPageNumber(latest, 1));
  }

  /// Revokes a pending invitation, then reads the list again. A `409` or
  /// `404` — used, expired or revoked meanwhile, or gone — shows the API's
  /// message over the list read again (AF-42h, AF-42i); any other refusal
  /// shows it over the list as it was, or over page 1 read again when a
  /// [reload] was asked meanwhile. A call while the list is busy — a
  /// revoke or a page in flight, when the screen holds every Revoke — sends
  /// nothing.
  Future<void> revoke(RegistrationInvitation invitation) async {
    if (_revoking || _pageInFlight) {
      return;
    }

    final epoch = this.epoch;
    _revoking = true;

    try {
      if (state case final InvitationListLoaded loaded) {
        state = InvitationListLoaded(loaded.query, loaded.page, busy: true);
      }

      final result = await _repository.revoke(arg, invitation.id);
      final failure = result.failureOrNull;

      if (!isCurrent(epoch)) {
        return;
      }

      // A reload asked meanwhile (a send landed) is honoured whatever the
      // revoke's outcome, so what was sent shows and the flag is not left to
      // send the next revoke's reload to page 1.
      final reread =
          failure == null ||
          failure.kind == FailureKind.conflict ||
          failure.kind == FailureKind.notFound ||
          _reloadWanted;

      if (!reread) {
        if (state case final InvitationListLoaded loaded) {
          state = InvitationListLoaded(
            loaded.query,
            loaded.page,
            revokeFailure: failure,
          );
        }

        return;
      }

      do {
        final firstPage = _reloadWanted;
        _reloadWanted = false;
        await request(firstPage ? withPageNumber(latest, 1) : latest);
      } while (_reloadWanted && isCurrent(epoch));

      if (!isCurrent(epoch)) {
        return;
      }

      if (state case final InvitationListLoaded loaded) {
        state = InvitationListLoaded(
          loaded.query,
          loaded.page,
          notice: failure == null ? 'Invitation revoked.' : null,
          revokeFailure: failure,
        );
      }
    } finally {
      if (isCurrent(epoch)) {
        _revoking = false;
      }
    }
  }

  bool get _pageInFlight => switch (state) {
    InvitationListLoaded(:final busy) => busy,
    _ => false,
  };

  @override
  InvitationQuery get initialQuery => const InvitationQuery();

  @override
  int pageNumberOf(InvitationQuery query) => query.pageNumber;

  @override
  InvitationQuery withPageNumber(InvitationQuery query, int pageNumber) =>
      InvitationQuery(status: query.status, pageNumber: pageNumber);

  @override
  Future<Result<Page<RegistrationInvitation>>> fetch(InvitationQuery query) =>
      _repository.list(arg, status: query.status, pageNumber: query.pageNumber);

  @override
  InvitationListState loadingState(InvitationQuery query) =>
      InvitationListLoading(query);

  /// A fresh page drops the notice and the revoke failure: they were about
  /// the page before it.
  @override
  InvitationListState loadedState(
    InvitationQuery query,
    Page<RegistrationInvitation> page, {
    bool busy = false,
  }) => InvitationListLoaded(query, page, busy: busy);

  @override
  InvitationListState failedState(InvitationQuery query, Failure failure) =>
      InvitationListFailed(query, failure);
}
