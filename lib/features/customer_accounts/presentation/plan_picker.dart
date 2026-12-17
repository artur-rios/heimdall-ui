import 'package:material_ui/material_ui.dart';

import '../../plans/domain/plan.dart';
import '../../welcome/domain/plans.dart';
import '../../welcome/domain/product.dart' show contactEmail;

/// The plans to choose from, each with a Monthly/Yearly switch's price and a
/// button that carries [actionLabel].
///
/// [plans] come from the API with their prices (FR-CA-18); a plan with no
/// price for the cycle shows its limits only, with no button, since nothing
/// can be bought (billing is off). With no plans at all (the API did not
/// answer), the page's own plans stand in with their limits, "Price shown at
/// checkout" and the button (AF-48e).
class PlanPicker extends StatefulWidget {
  const PlanPicker({
    required this.plans,
    required this.actionLabel,
    required this.onChosen,
    this.currentPlan,
    this.currentCycle,
    this.busy = false,
    super.key,
  });

  final List<Plan> plans;
  final String actionLabel;

  /// Called with the plan's code and `monthly` or `yearly`.
  final void Function(String plan, String cycle) onChosen;

  /// The plan and cycle in force, marked and not offered again.
  final String? currentPlan;
  final String? currentCycle;

  final bool busy;

  @override
  State<PlanPicker> createState() => _PlanPickerState();
}

class _PlanPickerState extends State<PlanPicker> {
  late String _cycle = widget.currentCycle == 'yearly' ? 'yearly' : 'monthly';

  bool get _standIn => widget.plans.isEmpty;

  List<Plan> get _plans => widget.plans.isNotEmpty
      ? widget.plans
      : <Plan>[
          for (final plan in pricingPlans)
            Plan(
              code: plan.code,
              name: plan.name,
              maxScopes: plan.scopes,
              maxUsers: plan.users,
            ),
        ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<String>(
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(value: 'monthly', label: Text('Monthly')),
              ButtonSegment<String>(value: 'yearly', label: Text('Yearly')),
            ],
            selected: <String>{_cycle},
            onSelectionChanged: (selection) =>
                setState(() => _cycle = selection.first),
          ),
        ),
        for (final plan in _plans) ...<Widget>[
          const SizedBox(height: 12),
          _PlanCard(
            plan: plan,
            cycle: _cycle,
            actionLabel: widget.actionLabel,
            current: plan.code == widget.currentPlan,
            inForce:
                plan.code == widget.currentPlan &&
                _cycle == widget.currentCycle,
            busy: widget.busy,
            standIn: _standIn,
            onChosen: () => widget.onChosen(plan.code, _cycle),
            theme: theme,
          ),
        ],
        if (_plans.any(
          (plan) => _pricesOf(plan, _cycle).isNotEmpty,
        )) ...<Widget>[
          const SizedBox(height: 12),
          const Text(priceCurrencyNote),
        ]
        // AF-48j: the API listed the plans with no price (billing is off, or
        // Moneta's prices could not be read), so none can be bought here.
        else if (!_standIn) ...<Widget>[
          const SizedBox(height: 12),
          const Text(
            "Plans can't be bought here right now. Write to $contactEmail "
            'for help.',
          ),
        ],
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.cycle,
    required this.actionLabel,
    required this.current,
    required this.inForce,
    required this.busy,
    required this.standIn,
    required this.onChosen,
    required this.theme,
  });

  final Plan plan;
  final String cycle;
  final String actionLabel;
  final bool current;
  final bool inForce;
  final bool busy;

  /// The page's own plan, standing in for the API's: its price is unknown
  /// here, and the checkout shows it.
  final bool standIn;
  final VoidCallback onChosen;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final prices = _pricesOf(plan, cycle);
    final priceText = standIn
        ? priceShownAtCheckout
        : formatPrices(prices, cycle == 'yearly' ? 'year' : 'month');
    final buyable = standIn || prices.isNotEmpty;

    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(plan.name, style: theme.textTheme.titleMedium),
                if (current) const Chip(label: Text('Current plan')),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${plan.maxScopes} scopes, '
              '${groupThousands(plan.maxUsers)} users',
            ),
            if (priceText.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(priceText, style: theme.textTheme.bodyLarge),
            ],
            if (buyable) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: busy || inForce ? null : onChosen,
                  child: Text(actionLabel),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

List<Price> _pricesOf(Plan plan, String cycle) =>
    cycle == 'yearly' ? plan.yearly : plan.monthly;
