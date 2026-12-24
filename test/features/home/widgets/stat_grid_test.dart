import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/home/presentation/widgets/stat_grid.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Lays seven tiles out in a room [width] wide and returns how many share
  /// the first row.
  Future<int> columnsAt(WidgetTester tester, double width) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: StatGrid(
                children: <Widget>[
                  for (var i = 0; i < 7; i++)
                    SizedBox(key: ValueKey<int>(i), height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final top = tester.getTopLeft(find.byKey(const ValueKey<int>(0))).dy;

    return <int>[
      for (var i = 0; i < 7; i++)
        if (tester.getTopLeft(find.byKey(ValueKey<int>(i))).dy == top) i,
    ].length;
  }

  testWidgets('GivenAPhonesRoom_WhenLaidOut_ThenTheTilesTakeOneColumn', (
    tester,
  ) async {
    // Given / When / Then
    // Two columns on a phone squeeze each tile into its stacked form, whose
    // wrapped captions leave the tiles of a row at different heights.
    expect(await columnsAt(tester, 328), 1);
  });

  testWidgets('GivenATabletsRoom_WhenLaidOut_ThenTheTilesTakeTwoColumns', (
    tester,
  ) async {
    // Given / When / Then
    expect(await columnsAt(tester, 616), 2);
  });

  testWidgets('GivenADesktopsRoom_WhenLaidOut_ThenTheTilesTakeThreeColumns', (
    tester,
  ) async {
    // Given / When / Then
    expect(await columnsAt(tester, 1064), 3);
  });
}
