import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('GivenAnInstant_WhenFormatted_ThenItShowsTheLocalDateAndTime', (
    tester,
  ) async {
    // Given
    final at = DateTime(2026, 10, 14, 9, 5).toUtc();
    late String formatted;

    // When
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(alwaysUse24HourFormat: true),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              formatted = formatDateTime(context, at);

              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    // Then — the local wall-clock time, not the UTC one
    expect(formatted, contains('09:05'));
    expect(formatted, contains('2026'));
  });

  // A free plan's last day is read months ahead: the year must show.
  testWidgets('GivenADate_WhenFormatted_ThenItShowsTheLocalDayWithItsYear', (
    tester,
  ) async {
    // Given
    final at = DateTime(2027, 1, 31, 23, 59, 59).toUtc();
    late String formatted;

    // When
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            formatted = formatDate(context, at);

            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // Then — the local day, not the UTC one
    expect(formatted, 'Jan 31, 2027');
  });
}
