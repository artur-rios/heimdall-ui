import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart';

void main() {
  group('FR-CA-18: a plan price in every currency', () {
    test('GivenBrlAndUsd_WhenFormatted_ThenBrlThenUsd', () {
      // When — in the order the API lists them, USD first
      final text = formatPrices(const <Price>[
        Price(amount: 990, currencyCode: 'USD'),
        Price(amount: 4900, currencyCode: 'BRL'),
      ], 'month');

      // Then
      expect(text, r'R$ 49,00 / US$ 9.90 per month');
    });

    test('GivenUsdOnly_WhenFormatted_ThenUsdOnly', () {
      // When
      final text = formatPrices(const <Price>[
        Price(amount: 9900, currencyCode: 'USD'),
      ], 'year');

      // Then
      expect(text, r'US$ 99.00 per year');
    });

    test('GivenBrlOnly_WhenFormatted_ThenBrlOnly', () {
      // When — Review Focus 4: a price sold in one currency only
      final text = formatPrices(const <Price>[
        Price(amount: 4900, currencyCode: 'BRL'),
      ], 'month');

      // Then
      expect(text, r'R$ 49,00 per month');
    });

    test('GivenAMalformedPrice_WhenFormatted_ThenItIsLeftOut', () {
      // When — as the pages' script leaves them out
      final text = formatPrices(const <Price>[
        Price(amount: -5, currencyCode: 'BRL'),
        Price(amount: 900, currencyCode: ''),
        Price(amount: 990, currencyCode: 'USD'),
      ], 'month');

      // Then
      expect(text, r'US$ 9.90 per month');
      expect(
        formatPrices(const <Price>[
          Price(amount: 900, currencyCode: 'US'),
        ], 'month'),
        '',
      );
    });

    test('GivenNoPrice_WhenFormatted_ThenEmpty', () {
      // Then
      expect(formatPrices(const <Price>[], 'month'), '');
    });

    test('GivenThousands_WhenFormatted_ThenEachCurrencyGroupsItsOwnWay', () {
      // When
      final text = formatPrices(const <Price>[
        Price(amount: 123456, currencyCode: 'USD'),
        Price(amount: 654321, currencyCode: 'BRL'),
      ], 'year');

      // Then
      expect(text, r'R$ 6.543,21 / US$ 1,234.56 per year');
    });

    test(
      'GivenAnotherCurrency_WhenFormatted_ThenItsCodeLeadsAfterBrlAndUsd',
      () {
        // When
        final text = formatPrices(const <Price>[
          Price(amount: 900, currencyCode: 'EUR'),
          Price(amount: 990, currencyCode: 'USD'),
        ], 'month');

        // Then
        expect(text, r'US$ 9.90 / EUR 9.00 per month');
      },
    );
  });
}
