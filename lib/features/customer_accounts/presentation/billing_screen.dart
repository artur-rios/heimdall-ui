import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/app_shell.dart';
import '../../../shared/widgets/collection_states.dart';
import '../../welcome/domain/plans.dart';
import '../domain/customer_account.dart';
import 'billing_controller.dart';

/// UI-48 — a customer's plan and usage, read-only until billing ships.
class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  BillingController get _controller =>
      ref.read(billingControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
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
          onRetry: _controller.load,
        ),
        BillingLoaded(:final account) => _Account(account: account),
      },
    );
  }
}

class _Account extends StatelessWidget {
  const _Account({required this.account});

  final CustomerAccount account;

  @override
  Widget build(BuildContext context) {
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
                      Chip(label: Text(account.status.label)),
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
