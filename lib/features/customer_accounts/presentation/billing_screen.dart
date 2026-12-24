import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../welcome/domain/plans.dart';
import '../../welcome/domain/product.dart' show contactEmail;
import '../domain/customer_account.dart';
import 'billing_controller.dart';
import 'plan_picker.dart';

/// UI-48 — a customer's plan and usage, and how to subscribe, change plan or
/// update payment.
class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({this.checkoutCompleted = false, super.key});

  /// Whether the customer has just come back from paying.
  final bool checkoutCompleted;

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  BillingController get _controller =>
      ref.read(billingControllerProvider.notifier);

  // Kept for dispose, where a widget's ref is no longer safe to read.
  late final BillingController _poller;

  @override
  void dispose() {
    _poller.stopPolling();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _poller = _controller;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _controller.load(checkoutCompleted: widget.checkoutCompleted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingControllerProvider);

    return AppShell(
      currentRoute: '/billing',
      title: const Text('Billing'),
      body: switch (state) {
        BillingLoading() => const Center(child: CircularProgressIndicator()),
        BillingUnavailable(:final failure) => CollectionFailed(
          failure: failure,
          onRetry: () =>
              _controller.load(checkoutCompleted: widget.checkoutCompleted),
        ),
        BillingLoaded() => _Account(state: state),
      },
    );
  }
}

class _Account extends StatelessWidget {
  const _Account({required this.state});

  final BillingLoaded state;

  @override
  Widget build(BuildContext context) {
    final account = state.account;
    final theme = Theme.of(context);
    final planName = account.planName;
    final maxScopes = account.maxScopes;
    final maxUsers = account.maxUsers;
    final inForce = planName != null && maxScopes != null && maxUsers != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        inForce ? planName : 'Your plan',
                        style: theme.textTheme.titleLarge,
                      ),
                      BifrostStatusPill(
                        label: account.status.label,
                        tone: switch (account.status) {
                          CustomerAccountStatus.active => BifrostTone.success,
                          CustomerAccountStatus.pastDue => BifrostTone.warning,
                          CustomerAccountStatus.suspended => BifrostTone.error,
                          CustomerAccountStatus.noPlan => BifrostTone.neutral,
                        },
                      ),
                    ],
                  ),
                  if (account.complimentary && inForce) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      _freeLabel(context, account.complimentaryUntil),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (inForce) ...<Widget>[
                    _Usage(
                      label: '${account.scopes} of $maxScopes scopes',
                      used: account.scopes,
                      limit: maxScopes,
                    ),
                    const SizedBox(height: 16),
                    _Usage(
                      label:
                          '${groupThousands(account.users)} of '
                          '${groupThousands(maxUsers)} users',
                      used: account.users,
                      limit: maxUsers,
                    ),
                  ] else
                    Text(
                      "Your account has no active plan. You can't create "
                      'scopes or add users until it has one.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  const Divider(height: 32),
                  _Actions(state: state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _freeLabel(BuildContext context, DateTime? until) {
    if (until == null) {
      return 'Free';
    }

    final date = formatDate(context, until);

    return 'Free until $date';
  }
}

/// One limit: how much of it is used, in words and as a bar.
class _Usage extends StatelessWidget {
  const _Usage({required this.label, required this.used, required this.limit});

  final String label;
  final int used;
  final int limit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(label, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: limit <= 0 ? 1 : (used / limit).clamp(0, 1).toDouble(),
        semanticsLabel: label,
      ),
    ],
  );
}

/// What the customer can do: subscribe, change plan, update payment.
class _Actions extends ConsumerStatefulWidget {
  const _Actions({required this.state});

  final BillingLoaded state;

  @override
  ConsumerState<_Actions> createState() => _ActionsState();
}

class _ActionsState extends ConsumerState<_Actions> {
  bool _changing = false;

  BillingController get _controller =>
      ref.read(billingControllerProvider.notifier);

  /// [keeping] is the account's own plan and cycle chosen again: Moneta then
  /// drops a cheaper plan chosen for the next renewal (AF-48k).
  Future<void> _confirmChange(
    String plan,
    String cycle, {
    required bool keeping,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(keeping ? 'Keep your current plan?' : 'Change your plan?'),
        content: Text(
          keeping
              ? 'A change waiting for your next renewal, if any, is canceled.'
              : 'A change that costs more is charged now and shows once the '
                    'payment is confirmed; one that costs less starts at your '
                    'next renewal.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (!mounted) {
      return;
    }

    if (confirmed ?? false) {
      setState(() => _changing = false);
      await _controller.changePlan(plan, cycle);
    }
  }

  /// The words for a lapse, by the cause to show
  /// ([CustomerAccount.shownLapseCause]).
  static String _overdueHeading(LapseCause cause) => switch (cause) {
    LapseCause.subscriptionEnded => 'Subscription ended',
    LapseCause.grantEnded => 'Free plan ended',
    LapseCause.paymentFailed => 'Payment overdue',
  };

  static String _overdueAction(LapseCause cause) => switch (cause) {
    LapseCause.subscriptionEnded || LapseCause.grantEnded => 'Choose a plan',
    LapseCause.paymentFailed => 'Update your payment',
  };

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final account = state.account;
    final theme = Theme.of(context);
    final pastDue = account.status == CustomerAccountStatus.pastDue;
    final suspended = account.status == CustomerAccountStatus.suspended;
    // Moneta suspended it for an unpaid bill and keeps the subscription:
    // paying that bill restores it, and the API refuses a new checkout
    // (AF-48h).
    final billOpen = suspended && account.subscribed;
    final suspendedAt = account.suspendedAt;
    final deletionDueAt = account.deletionDueAt;
    final graceEndsAt = account.graceEndsAt;
    final periodEndsAt = account.currentPeriodEndsAt;
    final cycle = account.billingCycle;
    final noEnd = account.complimentary && account.complimentaryUntil == null;

    final manage = FilledButton.tonal(
      onPressed: state.busy ? null : _controller.managePayment,
      child: const Text('Manage payment'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (state.awaitingConfirmation) ...<Widget>[
          const Text(
            'Payment received. Your plan shows here once the payment '
            'provider confirms it.',
          ),
          if (state.confirmationStalled)
            const Text(
              'Still waiting for the payment provider. Reload this page in '
              'a few minutes.',
            ),
          const SizedBox(height: 12),
        ],
        if (state.notice case final notice?) ...<Widget>[
          Text(notice),
          const SizedBox(height: 12),
        ],
        if (state.error case final error?) ...<Widget>[
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 12),
        ],
        if (suspended) ...<Widget>[
          Text(
            [
              if (suspendedAt != null)
                'Suspended since ${formatDate(context, suspendedAt)}.'
              else
                'Your account is suspended.',
              if (billOpen)
                // After a lost dispute there may be no bill to pay: the
                // operator settles it.
                'Pay the open bill to restore your account, or write to '
                    '$contactEmail for help.'
              else if (deletionDueAt != null)
                'Your scopes will be deleted on '
                    '${formatDate(context, deletionDueAt)}.',
            ].join(' '),
            style: TextStyle(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 12),
        ],
        if (billOpen)
          Align(alignment: Alignment.centerLeft, child: manage)
        else if (noEnd)
          const Text('Your free plan has no end date.')
        else if (account.subscribed && !suspended) ...<Widget>[
          Text(
            '${account.planName ?? 'Your'} plan'
            '${cycle == null ? '' : ', billed $cycle'}',
            style: theme.textTheme.titleMedium,
          ),
          if (pastDue) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              _overdueHeading(account.shownLapseCause),
              style: TextStyle(color: theme.colorScheme.error),
            ),
            if (graceEndsAt != null)
              Text(
                '${_overdueAction(account.shownLapseCause)} '
                'by ${formatDate(context, graceEndsAt)}',
              ),
          ],
          if (periodEndsAt != null)
            Text(
              '${account.cancelsAtPeriodEnd ? 'Ends' : 'Renews'} on '
              '${formatDate(context, periodEndsAt)}',
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              if (pastDue) manage,
              OutlinedButton(
                onPressed: state.busy
                    ? null
                    : () => setState(() => _changing = !_changing),
                child: const Text('Change plan'),
              ),
              if (!pastDue) manage,
            ],
          ),
          if (_changing) ...<Widget>[
            const SizedBox(height: 12),
            PlanPicker(
              plans: state.plans,
              actionLabel: 'Choose',
              currentPlan: account.plan,
              currentCycle: cycle,
              busy: state.busy,
              onChosen: (plan, chosenCycle) => _confirmChange(
                plan,
                chosenCycle,
                keeping: plan == account.plan && chosenCycle == cycle,
              ),
            ),
          ],
        ] else ...<Widget>[
          if (pastDue) ...<Widget>[
            Text(
              _overdueHeading(account.shownLapseCause),
              style: TextStyle(color: theme.colorScheme.error),
            ),
            if (graceEndsAt != null)
              Text(
                '${_overdueAction(account.shownLapseCause)} '
                'by ${formatDate(context, graceEndsAt)}',
              ),
            const SizedBox(height: 12),
          ],
          PlanPicker(
            plans: state.plans,
            actionLabel: 'Subscribe',
            // After a payment the account is not subscribed until the
            // provider confirms it: paying again would charge twice.
            busy: state.busy || state.awaitingConfirmation,
            onChosen: _controller.subscribe,
          ),
        ],
      ],
    );
  }
}
