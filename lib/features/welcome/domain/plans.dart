/// A plan on the public page (UI-45). Static until billing ships, when the
/// page reads `GET /api/plans` instead.
class PricingPlan {
  const PricingPlan({
    required this.name,
    required this.scopes,
    required this.users,
    required this.monthlyUsd,
    required this.yearlyUsd,
  });

  final String name;

  /// The most scopes the plan's customer may own.
  final int scopes;

  /// The most users across all of those scopes together.
  final int users;

  final int monthlyUsd;

  /// Ten months' price for a year.
  final int yearlyUsd;
}

/// The plans the paid-service design sets, smallest first.
const List<PricingPlan> pricingPlans = <PricingPlan>[
  PricingPlan(
    name: 'Starter',
    scopes: 1,
    users: 1000,
    monthlyUsd: 9,
    yearlyUsd: 90,
  ),
  PricingPlan(
    name: 'Growth',
    scopes: 5,
    users: 10000,
    monthlyUsd: 29,
    yearlyUsd: 290,
  ),
  PricingPlan(
    name: 'Scale',
    scopes: 20,
    users: 50000,
    monthlyUsd: 79,
    yearlyUsd: 790,
  ),
];

/// Where a need larger than Scale is asked about: the controller's contact in
/// the privacy notice.
final Uri largerNeedsContact = Uri(
  scheme: 'mailto',
  path: 'arturdev@duck.com',
  query: 'subject=Heimdall%20plans',
);

/// [count] with thousands separated by commas, as the page shows limits.
String groupThousands(int count) =>
    count.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
