/// A plan on the public page (UI-45). Static until billing ships, when the
/// page reads `GET /api/plans` instead.
class PricingPlan {
  const PricingPlan({
    required this.code,
    required this.name,
    required this.tagline,
    required this.scopes,
    required this.users,
    required this.monthlyUsd,
    required this.yearlyUsd,
    this.popular = false,
  });

  /// The code the API names the plan by (FR-BI-01), which the grant and
  /// invitation forms send.
  final String code;

  final String name;

  /// Who the plan is for, in a line.
  final String tagline;

  /// The most scopes the plan's customer may own.
  final int scopes;

  /// The most users across all of those scopes together.
  final int users;

  final int monthlyUsd;

  /// Ten months' price for a year.
  final int yearlyUsd;

  /// The plan the page recommends; one at most.
  final bool popular;
}

/// The plans the paid-service design sets, smallest first.
const List<PricingPlan> pricingPlans = <PricingPlan>[
  PricingPlan(
    code: 'starter',
    name: 'Starter',
    tagline: 'For a single app getting started.',
    scopes: 1,
    users: 1000,
    monthlyUsd: 9,
    yearlyUsd: 90,
  ),
  PricingPlan(
    code: 'growth',
    name: 'Growth',
    tagline: 'For a few apps and a growing audience.',
    scopes: 5,
    users: 10000,
    monthlyUsd: 29,
    yearlyUsd: 290,
    popular: true,
  ),
  PricingPlan(
    code: 'scale',
    name: 'Scale',
    tagline: 'For a portfolio of apps at scale.',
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
