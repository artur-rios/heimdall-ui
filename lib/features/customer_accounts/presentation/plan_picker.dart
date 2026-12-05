import 'package:material_ui/material_ui.dart';

import '../../../shared/formatting/money_format.dart';
import '../../plans/domain/plan.dart';
import '../../welcome/domain/plans.dart';

/// The plans to choose from, each with a Monthly/Yearly switch's price and a
/// button that carries [actionLabel].
///
/// [plans] come from the API with their prices; with none, the page's own
/// plans stand in with their limits and no price.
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
            onChosen: () => widget.onChosen(plan.code, _cycle),
            theme: theme,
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
    required this.onChosen,
    required this.theme,
  });

  final Plan plan;
  final String cycle;
  final String actionLabel;
  final bool current;
  final bool inForce;
  final bool busy;
  final VoidCallback onChosen;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final price = cycle == 'yearly' ? plan.yearly : plan.monthly;
    final priceText = price == null
        ? 'Price shown at checkout'
        : '${formatMoney(price.amount, price.currencyCode)} / '
              '${cycle == 'yearly' ? 'year' : 'month'}';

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
            const SizedBox(height: 4),
            Text(priceText, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: busy || inForce ? null : onChosen,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
