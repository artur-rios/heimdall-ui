import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/registration/domain/invitation_addresses.dart';

void main() {
  group('parseInvitationAddresses', () {
    test('GivenMixedSeparators_WhenParsed_ThenThreeAddresses', () {
      // Given
      const text = 'a@x.io, b@x.io\n\n c@x.io;';

      // When
      final addresses = parseInvitationAddresses(text);

      // Then
      expect(addresses, <String>['a@x.io', 'b@x.io', 'c@x.io']);
    });

    test(
      'GivenDuplicatesInAnotherCase_WhenParsed_ThenTheFirstOfEachIsKept',
      () {
        // Given
        const text =
            'Ada@Example.com; grace@example.com\nada@example.COM, '
            'GRACE@example.com; alan@example.com';

        // When
        final addresses = parseInvitationAddresses(text);

        // Then
        expect(addresses, <String>[
          'Ada@Example.com',
          'grace@example.com',
          'alan@example.com',
        ]);
      },
    );

    test(
      'GivenCarriageReturnsAndBlanks_WhenParsed_ThenOnlyAddressesRemain',
      () {
        // Given
        const text = '\r\n ada@example.com \r\n;;,  ,\r\n';

        // When
        final addresses = parseInvitationAddresses(text);

        // Then
        expect(addresses, <String>['ada@example.com']);
      },
    );

    test('GivenNothingButSeparators_WhenParsed_ThenNoAddress', () {
      // Given
      const text = ' ,; \n ';

      // When
      final addresses = parseInvitationAddresses(text);

      // Then
      expect(addresses, isEmpty);
    });

    test('GivenAnInvalidAddress_WhenParsed_ThenItIsKeptForTheApiToJudge', () {
      // Given
      const text = 'not-an-address, ada@example.com';

      // When
      final addresses = parseInvitationAddresses(text);

      // Then
      expect(addresses, <String>['not-an-address', 'ada@example.com']);
    });
  });

  group('validateInvitationAddresses', () {
    test('GivenNoAddress_WhenValidated_ThenOneIsAskedFor', () {
      // Given
      const addresses = <String>[];

      // When
      final message = validateInvitationAddresses(addresses);

      // Then
      expect(message, 'Enter at least one email address.');
    });

    test('GivenFiftyAddresses_WhenValidated_ThenTheyAreAccepted', () {
      // Given
      final addresses = <String>[
        for (var i = 0; i < maxInvitationAddresses; i++) 'p$i@example.com',
      ];

      // When
      final message = validateInvitationAddresses(addresses);

      // Then
      expect(maxInvitationAddresses, 50);
      expect(message, isNull);
    });

    test('GivenFiftyOneAddresses_WhenValidated_ThenTheyAreRefused', () {
      // Given
      final addresses = <String>[
        for (var i = 0; i < 51; i++) 'p$i@example.com',
      ];

      // When
      final message = validateInvitationAddresses(addresses);

      // Then
      expect(message, 'Up to 50 addresses at a time.');
    });
  });

  group('InvitationValidity', () {
    test('GivenEachValidity_WhenLabelled_ThenTheLabelIsTheSpecs', () {
      // Given / When
      final labels = InvitationValidity.values.map((v) => v.label);

      // Then
      expect(labels, <String>[
        '1 hour',
        '1 day',
        '7 days',
        '14 days',
        '30 days',
        'Custom',
      ]);
      expect(InvitationValidity.defaultValidity, InvitationValidity.sevenDays);
    });

    test('GivenEachFixedValidity_WhenTurnedIntoALifetime_ThenItsDuration', () {
      // Given
      const expected = <InvitationValidity, Duration>{
        InvitationValidity.oneHour: Duration(seconds: 3600),
        InvitationValidity.oneDay: Duration(seconds: 86400),
        InvitationValidity.sevenDays: Duration(seconds: 604800),
        InvitationValidity.fourteenDays: Duration(seconds: 1209600),
        InvitationValidity.thirtyDays: Duration(seconds: 2592000),
      };

      // When
      final lifetimes = <InvitationValidity, Duration>{
        for (final validity in expected.keys) validity: validity.lifetime(),
      };

      // Then
      expect(lifetimes, expected);
    });

    test('GivenACustomValidity_WhenTurnedIntoALifetime_ThenItIsItsHours', () {
      // Given
      const validity = InvitationValidity.custom;

      // When
      final lifetime = validity.lifetime(customHours: 36);

      // Then
      expect(lifetime, const Duration(hours: 36));
    });
  });

  group('parseCustomValidityHours', () {
    test('GivenTheBounds_WhenParsed_ThenBothAreAccepted', () {
      // Given / When / Then
      expect(parseCustomValidityHours('1'), 1);
      expect(parseCustomValidityHours(' 720 '), 720);
      expect(validateCustomValidityHours('1'), isNull);
      expect(validateCustomValidityHours('720'), isNull);
    });

    test('GivenZeroOr721Hours_WhenValidated_ThenTheRangeIsSaid', () {
      // Given
      const outside = <String>['0', '721'];

      // When
      final messages = outside.map(validateCustomValidityHours);

      // Then
      expect(messages, everyElement('Between 1 and 720 hours.'));
      expect(outside.map(parseCustomValidityHours), everyElement(isNull));
    });

    test('GivenNotAWholeNumber_WhenValidated_ThenTheRangeIsSaid', () {
      // Given
      const notWhole = <String>['', '1.5', 'abc', '-3', '24h'];

      // When
      final messages = notWhole.map(validateCustomValidityHours);

      // Then
      expect(messages, everyElement('Between 1 and 720 hours.'));
    });
  });
}
