/// What a plan costs for one billing cycle, in the currency's minor units
/// (cents for USD).
class Price {
  const Price({required this.amount, required this.currencyCode});

  final int amount;
  final String currencyCode;
}

/// A public plan (GET /api/plans): its limits and, when billing is on and the
/// payment provider answered, its prices. A price is `null` otherwise.
class Plan {
  const Plan({
    required this.code,
    required this.name,
    required this.maxScopes,
    required this.maxUsers,
    this.monthly,
    this.yearly,
  });

  final String code;
  final String name;
  final int maxScopes;
  final int maxUsers;
  final Price? monthly;
  final Price? yearly;
}
