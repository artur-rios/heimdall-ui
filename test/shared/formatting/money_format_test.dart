import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/shared/formatting/money_format.dart';

void main() {
  test('GivenWholeDollars_WhenFormatted_ThenNoCentsAreShown', () {
    expect(formatMoney(900, 'USD'), r'$9');
    expect(formatMoney(9000, 'USD'), r'$90');
  });

  test('GivenCents_WhenFormatted_ThenTheyAreShown', () {
    expect(formatMoney(949, 'USD'), r'$9.49');
    expect(formatMoney(905, 'USD'), r'$9.05');
  });

  test('GivenThousands_WhenFormatted_ThenTheyAreGrouped', () {
    expect(formatMoney(123400, 'USD'), r'$1,234');
  });

  test('GivenOtherCurrencies_WhenFormatted_ThenTheirSymbolOrCodeLeads', () {
    expect(formatMoney(2900, 'EUR'), '€29');
    expect(formatMoney(2900, 'BRL'), 'BRL 29');
  });
}
