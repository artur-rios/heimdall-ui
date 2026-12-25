import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/shared/widgets/record_state_pill.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, bool isDeleted) => tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: Scaffold(body: RecordStatePill(isDeleted: isDeleted)),
    ),
  );

  testWidgets(
    'GivenARecordThatIsNotDeleted_WhenRendered_ThenItIsASuccessPill',
    (tester) async {
      await pump(tester, false);

      expect(find.text('Active'), findsOneWidget);
      expect(
        tester.widget<BifrostStatusPill>(find.byType(BifrostStatusPill)).tone,
        BifrostTone.success,
      );
    },
  );

  testWidgets('GivenADeletedRecord_WhenRendered_ThenItIsANeutralPill', (
    tester,
  ) async {
    await pump(tester, true);

    expect(find.text('Deleted'), findsOneWidget);
    expect(
      tester.widget<BifrostStatusPill>(find.byType(BifrostStatusPill)).tone,
      BifrostTone.neutral,
    );
  });
}
