import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/deletion_impact_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump_app.dart';

const _impact = DeletionImpact(
  deleted: <ScopeImpact>[
    ScopeImpact(id: 's1', name: 'Acme', users: 3, applications: 1),
  ],
  frozen: <ScopeImpact>[
    ScopeImpact(
      id: 's2',
      name: 'Globex',
      users: 40,
      applications: 2,
      otherOwners: <String>['Grace Hopper', 'Alan Turing'],
    ),
  ],
  blocking: <ScopeImpact>[
    ScopeImpact(id: 's3', name: 'Initech', users: 1, applications: 0),
  ],
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Size size = expandedWindow,
    double? textScale,
  }) => pumpApp(
    tester,
    size: size,
    textScale: textScale,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  testWidgets('GivenAFrozenScope_ThenItsOtherOwnersAreNamed', (tester) async {
    // When
    await pump(tester, const DeletionImpactView(_impact, self: false));

    // Then
    expect(find.text('Will be deleted'), findsOneWidget);
    expect(find.text('3 users, 1 application'), findsOneWidget);
    expect(find.text('Will stay, without a paying account'), findsOneWidget);
    expect(find.textContaining('Grace Hopper and Alan Turing'), findsOneWidget);
    expect(find.text('Blocks this'), findsOneWidget);
    expect(find.text('Initech'), findsOneWidget);
  });

  testWidgets('GivenAnEmptyImpact_ThenNoDetailsAreAdded', (tester) async {
    // When
    final details = deletionConfirmDetails(
      const Success<DeletionImpact>(DeletionImpact()),
      self: true,
    );

    // Then
    expect(details, isNull);
  });

  testWidgets('GivenABlockingScope_ThenTheConfirmationIsHeld', (tester) async {
    // When
    final details = deletionConfirmDetails(
      const Success<DeletionImpact>(_impact),
      self: true,
    );

    // Then
    expect(details!.blocksConfirm, isTrue);
  });

  testWidgets(
    'GivenABlockingScopeOnAnErasureRequest_ThenTheConfirmationIsNotHeld',
    (tester) async {
      // Given
      final details = deletionConfirmDetails(
        const Success<DeletionImpact>(_impact),
        self: true,
        erasure: true,
      );

      // When
      await pump(tester, details!.content);

      // Then
      expect(details.blocksConfirm, isFalse);
      expect(find.text('Waits for another owner'), findsOneWidget);
      expect(
        find.textContaining('Your request is recorded and its deadline runs'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenTheImpactCannotBeRead_ThenTheConfirmationIsHeldAndSaysWhy',
    (tester) async {
      // Given
      final details = deletionConfirmDetails(
        const FailureResult<DeletionImpact>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
        self: false,
      );

      // When
      await pump(tester, details!.content);

      // Then
      expect(details.blocksConfirm, isTrue);
      expect(
        find.textContaining("What this deletion takes couldn't be read"),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenThreeWindowSizesAndLargeText_ThenNothingOverflows', (
    tester,
  ) async {
    for (final size in <Size>[compactWindow, mediumWindow, expandedWindow]) {
      // When
      await pump(
        tester,
        const DeletionImpactView(_impact, self: true),
        size: size,
        textScale: 2,
      );

      // Then
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
