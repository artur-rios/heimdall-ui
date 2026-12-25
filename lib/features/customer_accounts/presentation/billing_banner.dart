import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/date_time_format.dart';
import '../../../shared/layout/page_layout.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/session_controller.dart';
import '../../welcome/domain/product.dart' show contactEmail;
import '../domain/customer_account.dart';
import 'my_customer_account.dart';

/// UI-48 (AF-48i, FR-CA-16) — tells a customer whose account lapsed, or is
/// full, so on every screen, with a way to Billing.
///
/// Renders nothing at all when there is nothing to say (also while the account
/// loads or fails to load, and for a session that holds no account), so the
/// caller can place it unconditionally.
class BillingBanner extends ConsumerWidget {
  const BillingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);

    if (session is! Authenticated || !session.principal.isCustomer) {
      return const SizedBox.shrink();
    }

    final account = ref.watch(myCustomerAccountProvider).value;

    if (account == null) {
      return const SizedBox.shrink();
    }

    final message = _message(context, account);

    if (message == null) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;

    // A live region, as Notice is: it is announced when it appears after a
    // refresh.
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: scheme.errorContainer,
        child: Padding(
          // The band spans the panel, and what it holds lines up with the
          // page: its start at the page inset, and its last button's label or
          // glyph ending at it, as the toolbar's actions do.
          padding: EdgeInsets.fromLTRB(
            pagePadding(context),
            BifrostSpace.s12,
            pagePadding(context) - BifrostSpace.s12,
            BifrostSpace.s12,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.warning_amber_outlined,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
              // The button would lead to where the customer already is.
              if (!_onBilling(context))
                TextButton(
                  onPressed: () => context.go('/billing'),
                  child: const Text('Open Billing'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _onBilling(BuildContext context) =>
      GoRouter.of(context).state.uri.path == '/billing';

  /// The one message to show, by priority, or `null` when there is none.
  static String? _message(BuildContext context, CustomerAccount account) {
    final graceEndsAt = account.graceEndsAt;
    final deletionDueAt = account.deletionDueAt;
    final by = graceEndsAt == null
        ? ''
        : ' by ${formatDate(context, graceEndsAt)}';

    // A subscription Moneta suspended for an unpaid bill is restored by
    // paying that bill (AF-48i); otherwise by choosing a plan.
    final deletion = account.subscribed
        ? 'Pay the open bill to restore everything, or write to $contactEmail.'
        : deletionDueAt == null
        ? 'Choose a plan to restore everything.'
        : 'Your scopes will be deleted on ${formatDate(context, deletionDueAt)}; '
              'choose a plan before then to restore everything.';

    return switch (account.status) {
      CustomerAccountStatus.suspended =>
        "Your account is suspended: your apps can't sign anyone in. $deletion",
      CustomerAccountStatus.pastDue => switch (account.shownLapseCause) {
        LapseCause.subscriptionEnded =>
          'Your subscription has ended. Choose a plan$by to keep your scopes '
              'working.',
        LapseCause.grantEnded =>
          'Your free plan has ended. Choose a plan$by to keep your scopes '
              'working.',
        LapseCause.paymentFailed =>
          "Your payment didn't go through. Update it$by to keep your scopes "
              'working.',
      },
      CustomerAccountStatus.active when account.overScopeLimit =>
        'Your account has more scopes than its plan allows. Choose a larger '
            'plan or delete a scope.',
      CustomerAccountStatus.active when account.atUserLimit =>
        'Your plan is full: your apps take no new users. Choose a larger '
            'plan.',
      _ => null,
    };
  }
}
