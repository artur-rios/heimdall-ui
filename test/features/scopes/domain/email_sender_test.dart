import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/scopes/domain/email_sender.dart';

void main() {
  group('validateSenderAddress', () {
    test('GivenAnEmptyAddress_WhenValidated_ThenItIsAClearNotAnError', () {
      expect(validateSenderAddress('  '), isNull);
    });

    test('GivenAnAddress_WhenValidated_ThenItIsAccepted', () {
      expect(validateSenderAddress(' moneta@acme.example '), isNull);
    });

    test('GivenNoAt_WhenValidated_ThenItIsRefused', () {
      expect(validateSenderAddress('moneta'), 'Enter one email address.');
    });

    test('GivenANameAndAddress_WhenValidated_ThenItIsRefused', () {
      expect(
        validateSenderAddress('Moneta <moneta@acme.example>'),
        'Enter one email address.',
      );
    });

    test('GivenAnOverlongAddress_WhenValidated_ThenItIsRefused', () {
      expect(
        validateSenderAddress('${'a' * 250}@acme.example'),
        'Use at most 254 characters.',
      );
    });
  });

  group('validateSenderName', () {
    test('GivenAName_WhenValidated_ThenItIsAccepted', () {
      expect(validateSenderName("O'Brien, Café"), isNull);
    });

    test('GivenAnEmptyName_WhenValidated_ThenItIsAClearNotAnError', () {
      expect(validateSenderName(''), isNull);
    });

    for (final name in <String>[
      'A "B"',
      'A <B>',
      'a@b',
      r'A\B',
      'A\nB',
      'Moneta\u202E',
      'Mon\u200Beta',
      'Mon\u2028eta',
      'Mon\u2029eta',
      '\uFEFFMoneta',
      'Mon\u0085eta',
      'Mon\u00ADeta',
      'Mon\u2066eta',
    ]) {
      test('GivenTheName ${name}_WhenValidated_ThenItIsRefused', () {
        expect(
          validateSenderName(name),
          'Use no line breaks or invisible characters and none of " < > @ \\.',
        );
      });
    }

    test('GivenAnOverlongName_WhenValidated_ThenItIsRefused', () {
      expect(validateSenderName('a' * 65), 'Use at most 64 characters.');
    });
  });
}
