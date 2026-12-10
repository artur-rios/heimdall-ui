import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';

void main() {
  group('pricingPlans', () {
    test('GivenThePlans_WhenListed_ThenTheyCostTheCataloguesPrices', () {
      // When — each plan's code with its monthly and yearly price, in cents
      final prices = <String, (int, int)>{
        for (final plan in pricingPlans)
          plan.code: (plan.listedMonthlyPrice, plan.listedYearlyPrice),
      };

      // Then — the prices of the Paddle catalogue, in US dollars
      expect(listedPricesCurrency, 'USD');
      expect(prices, <String, (int, int)>{
        'starter': (900, 9000),
        'growth': (2900, 29000),
        'scale': (7900, 79000),
      });
    });

    test('GivenThePlans_WhenListed_ThenAYearCostsTenMonths', () {
      // Then — "Yearly · 2 months free"
      for (final plan in pricingPlans) {
        expect(plan.listedYearlyPrice, plan.listedMonthlyPrice * 10);
      }
    });
  });
}
