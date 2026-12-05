import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/money_format.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/plan_repository.dart';
import '../domain/plans.dart';
import 'welcome_layout.dart';

/// The plans the API lists, or none while it loads and when it fails: the
/// public page never waits on it and shows no error.
final FutureProvider<List<Plan>> welcomePlansProvider =
    FutureProvider.autoDispose<List<Plan>>((ref) async {
      try {
        final result = await ref.read(planRepositoryProvider).list();

        return result.valueOrNull ?? const <Plan>[];
      } catch (_) {
        return const <Plan>[];
      }
    });

/// UI-45's plans: monthly or yearly, side by side on a wide window and one
/// above another on a narrow one, the popular plan raised above the others.
class WelcomePricing extends ConsumerStatefulWidget {
  const WelcomePricing({
    required this.heading,
    required this.onJoin,
    required this.onContact,
    super.key,
  });

  final String heading;

  /// Takes the visitor to the waiting list.
  final VoidCallback onJoin;

  /// Opens [largerNeedsContact].
  final VoidCallback onContact;

  /// The card of the plan named [name].
  static Key cardKey(String name) => Key('welcome.plan.$name');

  /// The join button of the plan named [name].
  static Key joinKey(String name) => Key('welcome.plan.$name.join');

  @override
  ConsumerState<WelcomePricing> createState() => _WelcomePricingState();
}

class _WelcomePricingState extends ConsumerState<WelcomePricing> {
  bool _yearly = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = WelcomeWidth.of(MediaQuery.sizeOf(context).width);
    final live = <String, Plan>{
      for (final plan in ref.watch(welcomePlansProvider).value ?? <Plan>[])
        plan.code: plan,
    };
    final largestFallback = pricingPlans.last;
    final largest = live[largestFallback.code];
    final largestScopes = largest?.maxScopes ?? largestFallback.scopes;
    final largestUsers = largest?.maxUsers ?? largestFallback.users;

    final cards = <Widget>[
      for (final plan in pricingPlans)
        _PlanCard(
          plan: plan,
          live: live[plan.code],
          yearly: _yearly,
          fill: width != WelcomeWidth.compact,
          onJoin: widget.onJoin,
        ),
    ];

    return Column(
      children: <Widget>[
        WelcomeSectionHeading(
          title: widget.heading,
          subtitle:
              'Pay for the apps and people you have. Users count across all '
              'your scopes, and every plan has every feature.',
        ),
        const SizedBox(height: 32),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: false, label: Text('Monthly')),
            ButtonSegment<bool>(
              value: true,
              label: Text('Yearly · 2 months free'),
            ),
          ],
          selected: <bool>{_yearly},
          onSelectionChanged: (choice) =>
              setState(() => _yearly = choice.first),
        ),
        const SizedBox(height: 40),
        if (width == WelcomeWidth.compact)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final card in cards) ...<Widget>[
                card,
                if (card != cards.last) const SizedBox(height: 20),
              ],
            ],
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final card in cards) ...<Widget>[
                  Expanded(child: card),
                  if (card != cards.last) const SizedBox(width: 20),
                ],
              ],
            ),
          ),
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              'Need more than $largestScopes scopes or '
              '${groupThousands(largestUsers)} users?',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton(
              onPressed: widget.onContact,
              child: const Text('Contact us'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.live,
    required this.yearly,
    required this.fill,
    required this.onJoin,
  });

  final PricingPlan plan;

  /// What the API says of the plan; `null` while it loads or when it fails.
  final Plan? live;
  final bool yearly;

  /// Whether the card fills the row's height, its button at the bottom, as it
  /// does beside the other cards; one above another, each takes its own.
  final bool fill;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final popular = plan.popular;
    final scopes = live?.maxScopes ?? plan.scopes;
    final users = live?.maxUsers ?? plan.users;
    final price = yearly ? live?.yearly : live?.monthly;

    Widget feature(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.check_circle, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );

    return DecoratedBox(
      key: WelcomePricing.cardKey(plan.name),
      decoration: BoxDecoration(
        color: popular ? scheme.surfaceContainerLow : scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: popular ? scheme.primary : scheme.outlineVariant,
          width: popular ? 2 : 1,
        ),
        boxShadow: popular ? welcomeShadow(scheme, strength: 1.4) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  plan.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (popular)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        'Most popular',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              plan.tagline,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            if (price == null)
              Text(
                'Price shown at checkout',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 6,
                children: <Widget>[
                  Text(
                    formatMoney(price.amount, price.currencyCode),
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                      height: 1,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      yearly ? '/ year' : '/ month',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 24),
            Divider(color: scheme.outlineVariant, height: 1),
            const SizedBox(height: 24),
            feature(scopes == 1 ? '1 scope' : '$scopes scopes'),
            feature('${groupThousands(users)} users across your scopes'),
            feature('Every Heimdall feature'),
            const SizedBox(height: 16),
            if (fill) const Spacer(),
            SizedBox(
              width: double.infinity,
              child: popular
                  ? FilledButton(
                      key: WelcomePricing.joinKey(plan.name),
                      style: welcomeButtonStyle(context),
                      onPressed: onJoin,
                      child: const Text('Join the waiting list'),
                    )
                  : OutlinedButton(
                      key: WelcomePricing.joinKey(plan.name),
                      style: welcomeOutlinedStyle(context),
                      onPressed: onJoin,
                      child: const Text('Join the waiting list'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
