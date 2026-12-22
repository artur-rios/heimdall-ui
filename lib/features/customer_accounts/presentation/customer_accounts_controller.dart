import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import '../../../shared/paging/list_state.dart';
import '../../../shared/paging/paged_list_controller.dart';
import '../../welcome/domain/plans.dart';
import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';

/// What the customer-accounts list is asking the API for.
class CustomerAccountsQuery {
  const CustomerAccountsQuery({this.status, this.pageNumber = 1});

  /// Only the accounts in this effective status; every account when `null`.
  final CustomerAccountStatus? status;

  final int pageNumber;
}

/// How far the customer-accounts list has got.
sealed class CustomerAccountsState
    implements ListState<CustomerAccountsQuery, CustomerAccount> {
  const CustomerAccountsState(this.query);

  @override
  final CustomerAccountsQuery query;
}

/// The first page is on its way.
final class CustomerAccountsLoading extends CustomerAccountsState
    implements ListLoading<CustomerAccountsQuery, CustomerAccount> {
  const CustomerAccountsLoading(super.query);
}

/// A page is on screen.
final class CustomerAccountsLoaded extends CustomerAccountsState
    implements ListLoaded<CustomerAccountsQuery, CustomerAccount> {
  const CustomerAccountsLoaded(
    super.query,
    this.page, {
    this.busy = false,
    this.notice,
    this.actionFailure,
  });

  @override
  final Page<CustomerAccount> page;

  @override
  final bool busy;

  /// What the last grant, end, opening or forgetting did, once it is done.
  final String? notice;

  /// What the API said to the last grant, end, opening or forgetting it
  /// refused.
  final Failure? actionFailure;
}

/// The request failed; the query that failed is kept for the retry.
final class CustomerAccountsFailed extends CustomerAccountsState
    implements ListFailed<CustomerAccountsQuery, CustomerAccount> {
  const CustomerAccountsFailed(super.query, this.failure);

  @override
  final Failure failure;
}

final NotifierProvider<CustomerAccountsController, CustomerAccountsState>
customerAccountsControllerProvider =
    NotifierProvider<CustomerAccountsController, CustomerAccountsState>(
      CustomerAccountsController.new,
    );

/// UI-50 — the customer accounts as a System Admin reads them: filtered by
/// effective status, oldest first; a free plan granted or ended (UC-80,
/// UC-81), an account opened for an existing Scope Admin (UC-75), and a
/// pending checkout forgotten (UC-84).
class CustomerAccountsController
    extends
        PagedListController<
          CustomerAccountsQuery,
          CustomerAccount,
          CustomerAccountsState
        > {
  /// From a write until the reload after it. Paging and the filter are held
  /// meanwhile, so none can overtake the reload.
  bool _writing = false;

  CustomerAccountRepository get _repository =>
      ref.read(customerAccountRepositoryProvider);

  @override
  Future<void> load() async {
    if (!_writing) {
      await super.load();
    }
  }

  @override
  Future<void> goToPage(int pageNumber) async {
    if (!_writing) {
      await super.goToPage(pageNumber);
    }
  }

  /// The accounts in [status], or every account when `null`, from page 1.
  Future<void> setStatus(CustomerAccountStatus? status) async {
    if (!_writing) {
      await request(CustomerAccountsQuery(status: status));
    }
  }

  /// UC-80: puts [account] on [plan] free, until [until] or with no end.
  Future<void> grant(
    CustomerAccount account, {
    required String plan,
    DateTime? until,
  }) => _write(
    () => _repository.grant(account.id, plan: plan, until: until),
    done: '${_holder(account)} is on ${_planName(plan)}, free.',
  );

  /// UC-81: ends [account]'s free plan now.
  Future<void> endGrant(CustomerAccount account) => _write(
    () => _repository.endGrant(account.id),
    done: "${_holder(account)}'s free plan has ended.",
  );

  /// UC-84: forgets [account]'s pending checkout, so its holder can check
  /// out again.
  Future<void> forgetPendingCheckout(CustomerAccount account) => _write(
    () => _repository.forgetPendingCheckout(account.id),
    done:
        "${_holder(account)}'s pending checkout is forgotten: they can check "
        'out again.',
  );

  /// UC-75: opens an account for the Scope Admin [personId], named [name],
  /// on [plan] free when one is given.
  Future<void> open({
    required String personId,
    required String name,
    String? plan,
    DateTime? until,
  }) => _write(
    () => _repository.open(personId: personId, plan: plan, until: until),
    done: plan == null
        ? 'An account is open for $name.'
        : 'An account is open for $name, on ${_planName(plan)}, free.',
  );

  /// Sends [call]; on success reads the page again and says [done], on a
  /// refusal keeps the page and the refusal. A call during a write sends
  /// nothing.
  Future<void> _write(
    Future<Result<CustomerAccount>> Function() call, {
    required String done,
  }) async {
    if (_writing) {
      return;
    }

    final epoch = this.epoch;
    _writing = true;

    try {
      if (state case final CustomerAccountsLoaded loaded) {
        state = CustomerAccountsLoaded(loaded.query, loaded.page, busy: true);
      }

      final result = await call();

      if (!isCurrent(epoch)) {
        return;
      }

      if (result case FailureResult(:final failure)) {
        if (state case final CustomerAccountsLoaded loaded) {
          state = CustomerAccountsLoaded(
            loaded.query,
            loaded.page,
            actionFailure: failure,
          );
        }

        return;
      }

      await request(latest);

      if (!isCurrent(epoch)) {
        return;
      }

      if (state case final CustomerAccountsLoaded loaded) {
        state = CustomerAccountsLoaded(loaded.query, loaded.page, notice: done);
      }
    } finally {
      if (isCurrent(epoch)) {
        _writing = false;
      }
    }
  }

  static String _holder(CustomerAccount account) =>
      account.name ?? account.email ?? 'The account';

  static String _planName(String code) =>
      pricingPlans.where((plan) => plan.code == code).firstOrNull?.name ?? code;

  @override
  CustomerAccountsQuery get initialQuery => const CustomerAccountsQuery();

  @override
  int pageNumberOf(CustomerAccountsQuery query) => query.pageNumber;

  @override
  CustomerAccountsQuery withPageNumber(
    CustomerAccountsQuery query,
    int pageNumber,
  ) => CustomerAccountsQuery(status: query.status, pageNumber: pageNumber);

  @override
  Future<Result<Page<CustomerAccount>>> fetch(CustomerAccountsQuery query) =>
      _repository.list(
        page: query.pageNumber,
        pageSize: 20,
        status: query.status,
      );

  @override
  CustomerAccountsState loadingState(CustomerAccountsQuery query) =>
      CustomerAccountsLoading(query);

  @override
  CustomerAccountsState loadedState(
    CustomerAccountsQuery query,
    Page<CustomerAccount> page, {
    bool busy = false,
  }) => CustomerAccountsLoaded(query, page, busy: busy);

  @override
  CustomerAccountsState failedState(
    CustomerAccountsQuery query,
    Failure failure,
  ) => CustomerAccountsFailed(query, failure);
}
