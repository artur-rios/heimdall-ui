import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';

/// The signed-in customer's own account, or `null` when they hold none or it
/// couldn't be read. The billing banner reads it on every screen, and
/// [myCustomerAccountIdProvider] derives from it, so one invalidation is one
/// fetch.
final FutureProvider<CustomerAccount?> myCustomerAccountProvider =
    FutureProvider<CustomerAccount?>((ref) async {
      final result = await ref.watch(customerAccountRepositoryProvider).mine();

      return result.valueOrNull;
    });

/// The id of the signed-in customer's own account, or `null` when they hold
/// none or it couldn't be read. A screen offers a customer the actions on a
/// scope this account pays for (spec §6.2); the API decides in the end.
final FutureProvider<String?> myCustomerAccountIdProvider =
    FutureProvider<String?>((ref) async {
      final account = await ref.watch(myCustomerAccountProvider.future);

      return account?.id;
    });
