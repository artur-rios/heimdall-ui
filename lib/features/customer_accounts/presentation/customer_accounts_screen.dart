import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/layout/page_layout.dart';
import '../../../shared/widgets/adaptive_collection.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/list_scaffold.dart';
import '../../../shared/widgets/notice.dart';
import '../../persons/presentation/scope_admin_picker.dart';
import '../../welcome/domain/plans.dart';
import '../domain/customer_account.dart';
import 'customer_accounts_controller.dart';

/// UI-50 — the customer accounts, for System Admins: each account's holder,
/// effective status, plan and usage, filtered by status. A free plan is
/// granted or ended from its row (UC-80, UC-81), a pending checkout forgotten
/// (UC-84), and an account opened for an existing Scope Admin (UC-75).
class CustomerAccountsScreen extends ConsumerStatefulWidget {
  const CustomerAccountsScreen({super.key});

  static const Key openKey = Key('customerAccounts.open');
  static const Key planFieldKey = Key('customerAccounts.plan');

  /// The button that grants the account [id] a free plan.
  static Key grantKey(String id) => Key('customerAccounts.grant.$id');

  /// The button that ends the account [id]'s free plan.
  static Key endGrantKey(String id) => Key('customerAccounts.endGrant.$id');

  /// The button that forgets the account [id]'s pending checkout.
  static Key forgetCheckoutKey(String id) =>
      Key('customerAccounts.forgetCheckout.$id');

  @override
  ConsumerState<CustomerAccountsScreen> createState() =>
      _CustomerAccountsScreenState();
}

class _CustomerAccountsScreenState
    extends ConsumerState<CustomerAccountsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_controller.load());
    });
  }

  CustomerAccountsController get _controller =>
      ref.read(customerAccountsControllerProvider.notifier);

  Future<void> _grant(CustomerAccount account) async {
    final choice = await showDialog<_PlanChoice>(
      context: context,
      builder: (context) => _PlanDialog(
        title: 'Grant ${_holderOf(account)} a free plan',
        confirmLabel: 'Grant',
      ),
    );

    if (choice?.plan case final plan? when mounted) {
      await _controller.grant(account, plan: plan, until: choice!.until);
    }
  }

  Future<void> _endGrant(CustomerAccount account) async {
    final confirmed = await showConfirm(
      context: context,
      title: "End ${_holderOf(account)}'s free plan?",
      message:
          'The account is left with no plan: its scopes take no new users '
          'and it opens no new scope until it has one again.',
      confirmLabel: 'End free plan',
      destructive: true,
    );

    if (confirmed && mounted) {
      await _controller.endGrant(account);
    }
  }

  /// UC-84: Heimdall can't reach the subscription a stranded checkout
  /// created, so the System Admin refunds and cancels it in Moneta first.
  Future<void> _forgetCheckout(CustomerAccount account) async {
    final confirmed = await showConfirm(
      context: context,
      title: "Forget ${_holderOf(account)}'s pending checkout?",
      message:
          'Heimdall stops waiting for this checkout, and the customer can '
          'check out again. Refund the payment and cancel its subscription in '
          'Moneta first, or the customer pays twice.',
      confirmLabel: 'Forget pending checkout',
      destructive: true,
    );

    if (confirmed && mounted) {
      await _controller.forgetPendingCheckout(account);
    }
  }

  Future<void> _open() async {
    final admin = await showScopeAdminPicker(context: context);

    if (admin == null || !mounted) {
      return;
    }

    final choice = await showDialog<_PlanChoice>(
      context: context,
      builder: (context) => _PlanDialog(
        title: 'Open an account for ${admin.name}',
        confirmLabel: 'Open account',
        planOptional: true,
      ),
    );

    if (choice != null && mounted) {
      await _controller.open(
        personId: admin.id,
        name: admin.name,
        plan: choice.plan,
        until: choice.until,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customerAccountsControllerProvider);
    final loaded = state is CustomerAccountsLoaded ? state : null;
    final busy = loaded?.busy ?? false;

    return AppShell(
      currentRoute: '/system-settings',
      title: const Text('Customer accounts'),
      backRoute: '/system-settings',
      backTooltip: 'Back to system settings',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The filters and the notices take the listing's side margin and
          // column, so they start under the title with the table.
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pagePadding(context)),
            child: PageColumn.list(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: BifrostSpace.s12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        for (final (label, status)
                            in <(String, CustomerAccountStatus?)>[
                              ('All', null),
                              for (final status in CustomerAccountStatus.values)
                                (status.label, status),
                            ])
                          ChoiceChip(
                            label: Text(label),
                            selected: state.query.status == status,
                            onSelected: busy
                                ? null
                                : (_) => _controller.setStatus(status),
                          ),
                        FilledButton.icon(
                          key: CustomerAccountsScreen.openKey,
                          icon: const Icon(Icons.person_add_alt_outlined),
                          label: const Text('Open an account'),
                          onPressed: busy ? null : _open,
                        ),
                      ],
                    ),
                  ),
                  if (loaded?.notice case final notice?)
                    Padding(
                      padding: const EdgeInsets.only(top: BifrostSpace.s12),
                      child: Notice(notice, icon: Icons.check_circle_outline),
                    ),
                  if (loaded?.actionFailure case final failure?)
                    Padding(
                      padding: const EdgeInsets.only(top: BifrostSpace.s12),
                      child: Notice(failure.displayMessage, isError: true),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListScaffold(
              state: state,
              onRetry: _controller.load,
              forbidden: ListForbidden(
                message:
                    'Only a System Admin may see the customer accounts. '
                    'Nothing is wrong with your session.',
                actionLabel: 'Back to Home',
                onAction: () => context.go('/'),
              ),
              empty: (CustomerAccountsQuery query) => CollectionEmpty(
                title: query.status == null
                    ? 'No customer accounts.'
                    : 'No accounts are ${query.status!.label.toLowerCase()}.',
                message:
                    'A customer account is opened when an invited customer '
                    'signs up, or here, for an existing Scope Admin.',
                icon: Icons.receipt_long,
              ),
              loaded: (CustomerAccountsLoaded loaded) =>
                  AdaptiveCollection<CustomerAccount>(
                    items: loaded.page.items,
                    busy: loaded.busy,
                    pageNumber: loaded.page.pageNumber,
                    totalPages: loaded.page.totalPages,
                    totalItems: loaded.page.totalItems,
                    onPageChanged: _controller.goToPage,
                    titleLabel: 'Holder',
                    title: _holderOf,
                    subtitle: (account) => account.email ?? '',
                    columns: _columns(context, busy: loaded.busy),
                  ),
            ),
          ),
        ],
      ),
    );
  }

  List<CollectionColumn<CustomerAccount>> _columns(
    BuildContext context, {
    required bool busy,
  }) => <CollectionColumn<CustomerAccount>>[
    CollectionColumn<CustomerAccount>(
      label: 'Status',
      cell: (account) => _TwoLines(account.status.label, switch (account) {
        CustomerAccount(pendingCheckout: false) => null,
        CustomerAccount(pendingCheckoutAt: final since?) =>
          'Checkout pending since ${formatDate(context, since)}',
        _ => 'Checkout pending',
      }),
    ),
    // The plan and its free end share a cell, and so do the two usages, so
    // a row fits an expanded window, its actions included.
    CollectionColumn<CustomerAccount>(
      label: 'Plan',
      cell: (account) =>
          _TwoLines(account.planName ?? 'No plan', switch (account) {
            CustomerAccount(complimentary: false) => null,
            CustomerAccount(complimentaryUntil: final until?) =>
              'Free until '
                  '${formatDate(context, until)}',
            _ => 'Free, no end',
          }),
    ),
    CollectionColumn<CustomerAccount>(
      label: 'Usage',
      cell: (account) => _TwoLines(
        '${_usage(account.scopes, account.maxScopes)} '
            '${account.scopes == 1 && account.maxScopes == null ? 'scope' : 'scopes'}',
        '${_usage(account.users, account.maxUsers)} '
            '${account.users == 1 && account.maxUsers == null ? 'user' : 'users'}',
      ),
    ),
    CollectionColumn<CustomerAccount>(
      label: 'Actions',
      cell: (account) => Wrap(
        children: <Widget>[
          // AF-80c: an account without a holder is granted nothing.
          IconButton(
            key: CustomerAccountsScreen.grantKey(account.id),
            icon: const Icon(Icons.card_giftcard),
            tooltip: 'Grant ${_holderOf(account)} a free plan',
            onPressed: busy || account.holderless
                ? null
                : () => _grant(account),
          ),
          if (account.complimentary)
            IconButton(
              key: CustomerAccountsScreen.endGrantKey(account.id),
              icon: const Icon(Icons.event_busy),
              tooltip: "End ${_holderOf(account)}'s free plan",
              onPressed: busy || account.holderless
                  ? null
                  : () => _endGrant(account),
            ),
          // UC-84: only a checkout the API says is pending can be forgotten.
          if (account.pendingCheckout)
            IconButton(
              key: CustomerAccountsScreen.forgetCheckoutKey(account.id),
              icon: const Icon(Icons.remove_shopping_cart_outlined),
              tooltip: "Forget ${_holderOf(account)}'s pending checkout",
              onPressed: busy ? null : () => _forgetCheckout(account),
            ),
        ],
      ),
    ),
  ];
}

/// The holder's name, or "No holder" for an account whose holder is gone.
String _holderOf(CustomerAccount account) =>
    account.holderless ? 'No holder' : account.name ?? account.email ?? '—';

/// [first] over [second], the second smaller; [first] alone without one.
class _TwoLines extends StatelessWidget {
  const _TwoLines(this.first, this.second);

  final String first;
  final String? second;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(first),
      if (second case final second?)
        Text(second, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

/// "2 of 5", or the count alone when no plan sets a limit.
String _usage(int used, int? limit) => limit == null
    ? groupThousands(used)
    : '${groupThousands(used)} of ${groupThousands(limit)}';

/// A plan picked in [_PlanDialog]: none when [plan] is `null`.
typedef _PlanChoice = ({String? plan, DateTime? until});

/// Asks for a plan to grant free and, optionally, its last day.
class _PlanDialog extends StatefulWidget {
  const _PlanDialog({
    required this.title,
    required this.confirmLabel,
    this.planOptional = false,
  });

  final String title;
  final String confirmLabel;

  /// Whether "None" may be chosen, for an account opened with no plan.
  final bool planOptional;

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  String? _plan;
  DateTime? _until;

  /// The last day of the free plan, from tomorrow on. The plan ends at that
  /// day's close, the reader's time.
  Future<void> _pickUntil() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _until ?? today.add(const Duration(days: 30)),
      firstDate: today.add(const Duration(days: 1)),
      lastDate: today.add(const Duration(days: 365 * 5)),
      helpText: 'Free until',
    );

    if (picked != null && mounted) {
      setState(
        () => _until = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
          59,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canConfirm = widget.planOptional || _plan != null;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DropdownButtonFormField<String?>(
              key: CustomerAccountsScreen.planFieldKey,
              initialValue: _plan,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Free plan'),
              items: <DropdownMenuItem<String?>>[
                if (widget.planOptional)
                  const DropdownMenuItem<String?>(child: Text('None')),
                for (final plan in pricingPlans)
                  DropdownMenuItem<String?>(
                    value: plan.code,
                    child: Text(plan.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (plan) => setState(() {
                _plan = plan;
                if (plan == null) {
                  _until = null;
                }
              }),
            ),
            if (_plan != null) ...<Widget>[
              const SizedBox(height: 12),
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: _pickUntil,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _until == null
                          ? 'Free until'
                          : 'Free until '
                                '${formatDate(context, _until!)}',
                    ),
                  ),
                  if (_until != null)
                    IconButton(
                      tooltip: 'No end date',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _until = null),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: canConfirm
              ? () =>
                    Navigator.of(context)
                        .pop<_PlanChoice>((plan: _plan, until: _until))
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
