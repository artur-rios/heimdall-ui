import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';

/// The id of the signed-in customer's own account, or `null` when they hold
/// none or it couldn't be read. A screen offers a customer the actions on a
/// scope this account pays for (spec §6.2); the API decides in the end.
final FutureProvider<String?> myCustomerAccountIdProvider =
    FutureProvider<String?>((ref) async {
      final result = await ref.watch(customerAccountRepositoryProvider).mine();

      return result.valueOrNull?.id;
    });

/// The signed-in customer's own account, or `null` when they hold none or it
/// couldn't be read. The billing banner reads it on every screen.
final FutureProvider<CustomerAccount?> myCustomerAccountProvider =
    FutureProvider<CustomerAccount?>((ref) async {
      final result = await ref.watch(customerAccountRepositoryProvider).mine();

      return result.valueOrNull;
    });
