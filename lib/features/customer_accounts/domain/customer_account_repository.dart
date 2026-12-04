import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/envelope.dart';
import '../../../core/result/result.dart';
import 'customer_account.dart';

/// Customer accounts: the holder's own (UI-48), System Admins' list, grants
/// and moves (UI-49), and what a deletion would take with it.
abstract interface class CustomerAccountRepository {
  /// The caller's account; a `404` failure when they hold none.
  Future<Result<CustomerAccount>> mine();

  /// One page of the accounts, oldest first, only those in [status] when it
  /// is given.
  Future<Result<Page<CustomerAccount>>> list({
    required int page,
    required int pageSize,
    CustomerAccountStatus? status,
  });

  /// Opens an account for the Scope Admin [personId], on [plan] free until
  /// [until] (or with no end), or with no plan when [plan] is `null`.
  Future<Result<CustomerAccount>> open({
    required String personId,
    String? plan,
    DateTime? until,
  });

  /// Puts the account on [plan] free, until [until] or with no end.
  Future<Result<CustomerAccount>> grant(
    String accountId, {
    required String plan,
    DateTime? until,
  });

  /// Ends the account's free plan; it is left with no plan.
  Future<Result<CustomerAccount>> endGrant(String accountId);

  /// What deleting [personId] would take with them, or the caller when it is
  /// `null`; with [permanent], what UC-10's hard deletion takes, which also
  /// purges the logically deleted billed scopes they alone own.
  Future<Result<DeletionImpact>> deletionImpact({
    String? personId,
    bool permanent = false,
  });

  /// Bills the frozen scope [scopeId] to [accountId] (UC-82).
  Future<Result<void>> moveScope(String scopeId, String accountId);
}

final Provider<CustomerAccountRepository> customerAccountRepositoryProvider =
    Provider<CustomerAccountRepository>(
      (ref) => throw UnimplementedError(
        'customerAccountRepositoryProvider must be overridden',
      ),
    );
