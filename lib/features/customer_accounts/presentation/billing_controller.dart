import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';

/// How far UI-48's Billing page has got.
sealed class BillingState {
  const BillingState();
}

/// The account is being read.
final class BillingLoading extends BillingState {
  const BillingLoading();
}

/// The account could not be read.
final class BillingUnavailable extends BillingState {
  const BillingUnavailable(this.failure);

  final Failure failure;
}

/// The customer's account is on screen.
final class BillingLoaded extends BillingState {
  const BillingLoaded(this.account);

  final CustomerAccount account;
}

final NotifierProvider<BillingController, BillingState>
billingControllerProvider = NotifierProvider<BillingController, BillingState>(
  BillingController.new,
);

/// UI-48 — a customer's own account: status, plan and usage (UC-75).
class BillingController extends Notifier<BillingState>
    with BuildEpoch<BillingState> {
  @override
  BillingState build() {
    startEpoch();

    return const BillingLoading();
  }

  Future<void> load() async {
    state = const BillingLoading();

    final epoch = this.epoch;
    final result = await ref.read(customerAccountRepositoryProvider).mine();

    // Reset since it was asked: the answer is an earlier session's.
    if (!isCurrent(epoch)) {
      return;
    }

    state = result.fold(
      onSuccess: BillingLoaded.new,
      onFailure: BillingUnavailable.new,
    );
  }
}
