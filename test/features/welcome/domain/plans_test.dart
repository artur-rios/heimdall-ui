import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';

void main() {
  group('pricingPlans', () {
    test('GivenThePlans_WhenListed_ThenTheyHaveTheApisCodesAndLimits', () {
      // When — each plan's code with its scopes and users; the prices are
      // the API's alone (FR-CA-18)
      final limits = <String, (int, int)>{
        for (final plan in pricingPlans) plan.code: (plan.scopes, plan.users),
      };

      // Then
      expect(limits, <String, (int, int)>{
        'starter': (1, 1000),
        'growth': (5, 10000),
        'scale': (20, 50000),
      });
    });
  });
}
