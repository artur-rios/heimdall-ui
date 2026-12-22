import 'product.dart' show contactEmail;

/// A plan's marketing copy on the public page (UI-45), with the limits the
/// page falls back to when `GET /api/plans` does not answer. The prices are
/// the API's alone, which are Moneta's (FR-CA-18): the page lists none of its
/// own.
///
/// The web build's static `/pricing` page is written from the same plans and
/// wording by `tool/build_static_pages.dart`, so this file stays free of
/// Flutter imports.
class PricingPlan {
  const PricingPlan({
    required this.code,
    required this.name,
    required this.tagline,
    required this.scopes,
    required this.users,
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
  ),
  PricingPlan(
    code: 'growth',
    name: 'Growth',
    tagline: 'For a few apps and a growing audience.',
    scopes: 5,
    users: 10000,
    popular: true,
  ),
  PricingPlan(
    code: 'scale',
    name: 'Scale',
    tagline: 'For a portfolio of apps at scale.',
    scopes: 20,
    users: 50000,
  ),
];

/// Where a need larger than Scale is asked about: the controller's contact in
/// the privacy notice.
final Uri largerNeedsContact = Uri(
  scheme: 'mailto',
  path: contactEmail,
  query: 'subject=Heimdall%20plans',
);

/// What a plan's price reads in the app when the API's plans could not be
/// read and the page's own stand in (AF-48e).
const String priceShownAtCheckout = 'Price shown at checkout';

/// The line under the plans' heading.
const String pricingSummary =
    'Pay for the apps and people you have. Users count across all your '
    'scopes, and every plan has every feature.';

/// The label of the monthly prices.
const String monthlyPricesLabel = 'Monthly';

/// The label of the yearly prices.
const String yearlyPricesLabel = 'Yearly · 2 months free';

/// The badge of the plan the page recommends.
const String popularPlanBadge = 'Most popular';

/// The question under the plans, for the largest plan's [scopes] and
/// [users], and the label of the link that answers it ([largerNeedsContact]).
String largerNeedsQuestion({required int scopes, required int users}) =>
    'Need more than $scopes scopes or ${groupThousands(users)} users?';

const String contactUsLabel = 'Contact us';

/// A plan's features, as its card lists them, for a plan of [scopes] scopes
/// and [users] users.
List<String> planFeatures({required int scopes, required int users}) =>
    <String>[
      scopes == 1 ? '1 scope' : '$scopes scopes',
      '${groupThousands(users)} users across your scopes',
      'Every Heimdall feature',
    ];

/// [count] with thousands separated by commas, as the page shows limits.
String groupThousands(int count) =>
    count.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
