import '../../features/welcome/domain/plans.dart' show groupThousands;

const Map<String, String> _symbols = <String, String>{
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
};

/// An amount in minor units (cents) as the currency's price: "$9", "$9.49".
/// Cents show only when there are some; a currency without a known symbol
/// leads with its code ("BRL 29"). It assumes a currency of two decimal
/// places, as the catalogue's USD is: a currency with none (JPY) would show a
/// hundredth of its price.
String formatMoney(int minorUnits, String currencyCode) {
  final whole = minorUnits ~/ 100;
  final cents = minorUnits % 100;
  final number = cents == 0
      ? groupThousands(whole)
      : '${groupThousands(whole)}.${cents.toString().padLeft(2, '0')}';
  final symbol = _symbols[currencyCode.toUpperCase()];

  return symbol == null ? '$currencyCode $number' : '$symbol$number';
}
