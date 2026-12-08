import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/result/result.dart';
import '../../../core/state/build_epoch.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/plan_repository.dart';
import '../../scopes/presentation/scope_changes.dart'
    show scopeSuspendedProvider;
import '../domain/customer_account.dart';
import '../domain/customer_account_repository.dart';
import 'my_customer_account.dart';

/// Opens an address outside the app; a seam so tests can see what was opened.
typedef BillingLauncher = Future<bool> Function(
  Uri url, {
  required LaunchMode mode,
  String? webOnlyWindowName,
});

final Provider<BillingLauncher> billingLauncherProvider =
    Provider<BillingLauncher>((ref) => launchUrl);

/// Whether this is the web build, where the pages open in a window by name.
final Provider<bool> billingIsWebProvider = Provider<bool>((ref) => kIsWeb);

/// How often, and how many times, the account is read after a checkout.
const Duration billingPollInterval = Duration(seconds: 3);
const int billingPollTries = 10;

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
  const BillingLoaded(
    this.account, {
    this.plans = const <Plan>[],
    this.notice,
    this.error,
    this.busy = false,
    this.awaitingConfirmation = false,
    this.confirmationStalled = false,
  });

  final CustomerAccount account;

  /// The plans with their prices; empty when they could not be read.
  final List<Plan> plans;

  /// What the last action answered, or what it failed with.
  final String? notice;
  final String? error;

  /// Whether an action is being sent.
  final bool busy;

  /// Whether a checkout was paid and the account has yet to show it.
  final bool awaitingConfirmation;

  /// Whether the polls ran out with the account still not showing it.
  final bool confirmationStalled;

  BillingLoaded copyWith({
    CustomerAccount? account,
    List<Plan>? plans,
    String? notice,
    String? error,
    bool? busy,
    bool? awaitingConfirmation,
    bool? confirmationStalled,
  }) => BillingLoaded(
    account ?? this.account,
    plans: plans ?? this.plans,
    notice: notice,
    error: error,
    busy: busy ?? this.busy,
    awaitingConfirmation: awaitingConfirmation ?? this.awaitingConfirmation,
    confirmationStalled: confirmationStalled ?? this.confirmationStalled,
  );
}

final NotifierProvider<BillingController, BillingState>
billingControllerProvider = NotifierProvider<BillingController, BillingState>(
  BillingController.new,
);

/// UI-48 — a customer's own account: status, plan and usage (UC-75), and
/// what the customer can do about it: subscribe (UC-76), change plan (UC-77)
/// and manage payment (UC-78).
class BillingController extends Notifier<BillingState>
    with BuildEpoch<BillingState> {
  Timer? _poll;
  int _tries = 0;
  bool _reading = false;

  @override
  BillingState build() {
    startEpoch();
    ref.onDispose(_stopPolling);

    return const BillingLoading();
  }

  /// Reads the account and the plans. With [checkoutCompleted] the customer
  /// has just paid: the account is read again until it shows the subscription.
  Future<void> load({bool checkoutCompleted = false}) async {
    _stopPolling();
    state = const BillingLoading();

    final epoch = this.epoch;
    final answers = await (
      ref.read(customerAccountRepositoryProvider).mine(),
      ref.read(planRepositoryProvider).list(),
    ).wait;

    // Reset since it was asked: the answer is an earlier session's.
    if (!isCurrent(epoch)) {
      return;
    }

    final (account, plans) = answers;

    if (account.isSuccess) {
      _accountChanged();
    }

    state = account.fold(
      onSuccess: (value) => BillingLoaded(
        value,
        plans: plans.valueOrNull ?? const <Plan>[],
        awaitingConfirmation: checkoutCompleted && !value.subscribed,
      ),
      onFailure: BillingUnavailable.new,
    );

    if (checkoutCompleted && account.valueOrNull?.subscribed == false) {
      _startPolling();
    }
  }

  /// The banner reads the account again, and so does the suspended check of
  /// the suspended check of the scopes: a payment can restore them.
  void _accountChanged() {
    ref.invalidate(myCustomerAccountProvider);
    ref.invalidate(scopeSuspendedProvider);
  }

  /// Sends the customer to the hosted checkout of [plan] on [cycle].
  Future<void> subscribe(String plan, String cycle) => _open(
    () => ref.read(customerAccountRepositoryProvider).checkout(plan, cycle),
  );

  /// Opens the provider's customer portal, in this window too: a window opened
  /// after the awaited call is blocked by some browsers (Safari), and the
  /// launcher reports success on the web whether or not it opened.
  Future<void> managePayment() =>
      _open(() => ref.read(customerAccountRepositoryProvider).portal());

  /// Moves the subscription; the API's answer is shown and the account read
  /// again.
  Future<void> changePlan(String plan, String cycle) async {
    final loaded = _begin();

    if (loaded == null) {
      return;
    }

    final epoch = this.epoch;
    final result = await ref
        .read(customerAccountRepositoryProvider)
        .changePlan(plan, cycle);

    if (!isCurrent(epoch)) {
      return;
    }

    switch (result) {
      case Success<String?>(:final value):
        final account = await ref
            .read(customerAccountRepositoryProvider)
            .mine();

        if (!isCurrent(epoch)) {
          return;
        }

        _accountChanged();
        state = loaded.copyWith(
          account: account.valueOrNull,
          busy: false,
          notice: value ?? 'Your plan change was sent.',
        );
      case FailureResult<String?>(:final failure):
        state = loaded.copyWith(busy: false, error: failure.displayMessage);
    }
  }

  Future<void> _open(Future<Result<Uri>> Function() ask) async {
    final loaded = _begin();

    if (loaded == null) {
      return;
    }

    final epoch = this.epoch;
    final result = await ask();

    if (!isCurrent(epoch)) {
      return;
    }

    switch (result) {
      case Success<Uri>(:final value):
        final web = ref.read(billingIsWebProvider);
        final opened = await ref.read(billingLauncherProvider)(
          value,
          mode: web
              ? LaunchMode.platformDefault
              : LaunchMode.externalApplication,
          webOnlyWindowName: web ? '_self' : null,
        );

        if (!isCurrent(epoch)) {
          return;
        }

        state = loaded.copyWith(
          busy: false,
          error: opened ? null : "Couldn't open the page. Try again.",
        );
      case FailureResult<Uri>(:final failure):
        state = loaded.copyWith(busy: false, error: failure.displayMessage);
    }
  }

  /// Marks an action as sent, or `null` when there is no account on screen or
  /// one is already being sent.
  BillingLoaded? _begin() {
    final current = state;

    if (current is! BillingLoaded || current.busy) {
      return null;
    }

    final busy = current.copyWith(busy: true);
    state = busy;

    return busy;
  }

  void _startPolling() {
    _tries = 0;
    _poll = Timer.periodic(billingPollInterval, (_) => _refresh());
  }

  /// Stops the checkout poll; the screen calls it when it is left, so no tick
  /// fires over another screen.
  void stopPolling() => _stopPolling();

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> _refresh() async {
    if (_reading) {
      return;
    }

    _reading = true;
    final epoch = this.epoch;
    _tries++;

    try {
      final result = await ref.read(customerAccountRepositoryProvider).mine();

      if (!isCurrent(epoch)) {
        return;
      }

      final current = state;
      final account = result.valueOrNull;

      // The banner reads the account again only when this tick saw it
      // change, so a poll of an unchanged account costs it nothing.
      if (account != null &&
          (current is! BillingLoaded ||
              _bannerFactsDiffer(current.account, account))) {
        _accountChanged();
      }

      if (current is BillingLoaded && account != null) {
        state = BillingLoaded(
          account,
          plans: current.plans,
          notice: current.notice,
          error: current.error,
          busy: current.busy,
          awaitingConfirmation: !account.subscribed,
        );
      }

      if (account?.subscribed == true) {
        _stopPolling();
      }
    } finally {
      _reading = false;

      if (_tries >= billingPollTries) {
        _stopPolling();

        final current = state;

        if (isCurrent(epoch) &&
            current is BillingLoaded &&
            current.awaitingConfirmation &&
            !current.account.subscribed) {
          state = BillingLoaded(
            current.account,
            plans: current.plans,
            notice: current.notice,
            error: current.error,
            busy: current.busy,
            awaitingConfirmation: true,
            confirmationStalled: true,
          );
        }
      }
    }
  }
}

/// Whether [next] differs from [previous] in anything the billing banner
/// shows: status, plan, lapse fields or limits.
bool _bannerFactsDiffer(CustomerAccount previous, CustomerAccount next) =>
    previous.status != next.status ||
    previous.plan != next.plan ||
    previous.subscribed != next.subscribed ||
    previous.lapseCause != next.lapseCause ||
    previous.graceEndsAt != next.graceEndsAt ||
    previous.suspendedAt != next.suspendedAt ||
    previous.deletionDueAt != next.deletionDueAt ||
    previous.maxScopes != next.maxScopes ||
    previous.maxUsers != next.maxUsers ||
    previous.scopes != next.scopes ||
    previous.users != next.users;
