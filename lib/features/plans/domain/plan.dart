/// What a plan costs for one billing cycle in one currency, in the currency's
/// minor units (cents for BRL and USD).
class Price {
  const Price({required this.amount, required this.currencyCode});

  final int amount;
  final String currencyCode;
}

/// A public plan (GET /api/plans): its limits and, when billing is on, its
/// prices for each cycle, one per currency the provider sells it in. A cycle
/// with no price has an empty list.
class Plan {
  const Plan({
    required this.code,
    required this.name,
    required this.maxScopes,
    required this.maxUsers,
    this.monthly = const <Price>[],
    this.yearly = const <Price>[],
  });

  final String code;
  final String name;
  final int maxScopes;
  final int maxUsers;
  final List<Price> monthly;
  final List<Price> yearly;
}

/// The note under the prices: the checkout picks the currency.
const String priceCurrencyNote =
    'You pay in BRL or USD, depending on your billing country.';

/// [prices] for one cycle as the plan picker and the public pages show them
/// (FR-CA-18): BRL first, then USD, then any other currency by its code,
/// joined by " / ", and the [period] after them, as in
/// `R$ 49,00 / US$ 9.90 per month`. A price with a negative amount or a
/// currency code other than three letters is left out, as the script leaves
/// it out; no price left reads as the empty string.
///
/// The public pages' script, `tool/static_pages/pricing.js`, formats them the
/// same way: keep the two in step.
String formatPrices(List<Price> prices, String period) {
  final valid = <Price>[
    for (final price in prices)
      if (price.amount >= 0 && _currencyCode.hasMatch(price.currencyCode))
        price,
  ];

  if (valid.isEmpty) {
    return '';
  }

  int rank(Price price) => switch (price.currencyCode.toUpperCase()) {
    'BRL' => 0,
    'USD' => 1,
    _ => 2,
  };

  final ordered = <Price>[...valid]
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));

      return byRank != 0
          ? byRank
          : a.currencyCode.toUpperCase().compareTo(
              b.currencyCode.toUpperCase(),
            );
    });

  return '${ordered.map(_formatPrice).join(' / ')} per $period';
}

final RegExp _currencyCode = RegExp(r'^[A-Za-z]{3}$');

/// One price with two decimal places: `R$ 1.234,56` in reais, `US$ 1,234.56`
/// in dollars, and any other currency as its code before the dollars' form.
String _formatPrice(Price price) {
  final code = price.currencyCode.toUpperCase();
  final whole = (price.amount ~/ 100).toString();
  final cents = (price.amount % 100).toString().padLeft(2, '0');
  final brl = code == 'BRL';
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => brl ? '.' : ',',
  );
  final number = brl ? '$grouped,$cents' : '$grouped.$cents';

  return switch (code) {
    'BRL' => 'R\$ $number',
    'USD' => 'US\$ $number',
    _ => '$code $number',
  };
}
