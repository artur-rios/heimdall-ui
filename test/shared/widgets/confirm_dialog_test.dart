import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/shared/widgets/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

void main() {
  Future<void> openDialog(WidgetTester tester, String expected) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTypeToConfirm(
              context: context,
              title: 'Delete',
              message: 'This cannot be undone.',
              confirmationValue: expected,
              fieldLabel: 'Name',
              confirmLabel: 'Delete forever',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  bool confirmEnabled(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Delete forever'))
      .enabled;

  testWidgets(
    'GivenAPaddedName_WhenTheTrimmedNameIsTyped_ThenConfirmIsEnabled',
    (tester) async {
      // Given
      await openDialog(tester, '  Ada Lovelace ');

      // When
      await tester.enterText(find.byType(TextField), 'Ada Lovelace');
      await tester.pump();

      // Then
      expect(confirmEnabled(tester), isTrue);
    },
  );

  testWidgets('GivenAName_WhenTypedWithPadding_ThenConfirmIsEnabled', (
    tester,
  ) async {
    // Given
    await openDialog(tester, 'Ada Lovelace');

    // When
    await tester.enterText(find.byType(TextField), ' Ada Lovelace  ');
    await tester.pump();

    // Then
    expect(confirmEnabled(tester), isTrue);
  });

  testWidgets('GivenAName_WhenADifferentTextIsTyped_ThenConfirmStaysDisabled', (
    tester,
  ) async {
    // Given
    await openDialog(tester, 'Ada Lovelace');

    // When
    await tester.enterText(find.byType(TextField), 'ada lovelace');
    await tester.pump();

    // Then
    expect(confirmEnabled(tester), isFalse);
  });

  group('showConfirm', () {
    bool? answer;

    setUp(() => answer = null);

    Future<void> open(WidgetTester tester, {required bool destructive}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await showConfirm(
                context: context,
                title: 'Revoke',
                message: 'It stops working.',
                confirmLabel: 'Revoke it',
                destructive: destructive,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('GivenADestructiveDialog_WhenOpened_ThenCancelHasTheFocus', (
      tester,
    ) async {
      // When
      await open(tester, destructive: true);

      // Then Enter pressed by reflex cancels instead of confirming
      final cancel = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Cancel'),
      );
      expect(cancel.autofocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(answer, isFalse);
    });

    testWidgets('GivenADestructiveDialog_WhenOpened_ThenConfirmIsRed', (
      tester,
    ) async {
      // When
      await open(tester, destructive: true);

      // Then
      final scheme = Theme.of(tester.element(find.byType(AlertDialog)))
          .colorScheme;
      final style = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Revoke it'))
          .style!;
      expect(style.backgroundColor!.resolve(<WidgetState>{}), scheme.error);
      expect(style.foregroundColor!.resolve(<WidgetState>{}), scheme.onError);
    });

    testWidgets('GivenARoutineDialog_WhenOpened_ThenItKeepsTheDefaultLook', (
      tester,
    ) async {
      // When
      await open(tester, destructive: false);

      // Then
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Revoke it'),
            )
            .style,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .autofocus,
        isFalse,
      );
    });
  });

  testWidgets('GivenADestructiveTypedDialog_WhenOpened_ThenConfirmIsRed', (
    tester,
  ) async {
    // Given
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTypeToConfirm(
              context: context,
              title: 'Delete',
              message: 'Gone.',
              confirmationValue: 'x',
              fieldLabel: 'Name',
              confirmLabel: 'Delete forever',
              destructive: true,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    // When
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Then
    final scheme = Theme.of(tester.element(find.byType(AlertDialog)))
        .colorScheme;
    final style = tester
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Delete forever'),
        )
        .style!;
    expect(style.backgroundColor!.resolve(<WidgetState>{}), scheme.error);
  });

  group('window class', () {
    bool? answer;

    setUp(() => answer = null);

    Future<void> open(WidgetTester tester, Size size) async {
      useWindow(tester, size);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await showConfirm(
                context: context,
                title: 'Revoke',
                message: 'It stops working.',
                confirmLabel: 'Revoke it',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'GivenCompactWidth_WhenAConfirmationIsAsked_ThenItIsABottomSheetWithTheSameButtons',
      (tester) async {
        // When
        await open(tester, const Size(360, 800));

        // Then
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Revoke'), findsOneWidget);
        expect(find.text('It stops working.'), findsOneWidget);
        expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Revoke it'));
        await tester.pumpAndSettle();
        expect(answer, isTrue);
      },
    );

    testWidgets('GivenACompactSheet_WhenCancelled_ThenItReturnsFalse', (
      tester,
    ) async {
      await open(tester, const Size(360, 800));

      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(answer, isFalse);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets(
      'GivenACompactSheet_WhenTheBarrierIsTapped_ThenItReturnsFalse',
      (tester) async {
        await open(tester, const Size(360, 800));

        await tester.tapAt(const Offset(180, 20));
        await tester.pumpAndSettle();

        expect(answer, isFalse);
        expect(find.byType(BottomSheet), findsNothing);
      },
    );

    testWidgets(
      'GivenMediumWidth_WhenAConfirmationIsAsked_ThenItIsStillADialog',
      (tester) async {
        await open(tester, const Size(800, 600));

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
      },
    );

    testWidgets(
      'GivenCompactWidth_WhenATypedConfirmationIsAsked_ThenItIsASheetThatEnablesOnAMatch',
      (tester) async {
        useWindow(tester, const Size(360, 800));
        bool? typedAnswer;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => typedAnswer = await showTypeToConfirm(
                  context: context,
                  title: 'Delete',
                  message: 'Gone.',
                  confirmationValue: 'Ada',
                  fieldLabel: 'Name',
                  confirmLabel: 'Delete forever',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(confirmEnabled(tester), isFalse);
        await tester.enterText(find.byType(TextField), 'Ada');
        await tester.pump();
        expect(confirmEnabled(tester), isTrue);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete forever'));
        await tester.pumpAndSettle();
        expect(typedAnswer, isTrue);
      },
    );
  });

  group('dismissals and touch targets', () {
    Future<void> openBoth(
      WidgetTester tester,
      Size size,
      List<bool?> answers, {
      required bool typed,
    }) async {
      useWindow(tester, size);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answers.add(
                typed
                    ? await showTypeToConfirm(
                        context: context,
                        title: 'Delete',
                        message: 'Gone.',
                        confirmationValue: 'Ada',
                        fieldLabel: 'Name',
                        confirmLabel: 'Delete forever',
                      )
                    : await showConfirm(
                        context: context,
                        title: 'Revoke',
                        message: 'It stops working.',
                        confirmLabel: 'Revoke it',
                      ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    for (final typed in <bool>[false, true]) {
      final name = typed ? 'showTypeToConfirm' : 'showConfirm';

      testWidgets(
        'Given${name}InACompactSheet_WhenSystemBackIsPressed_ThenItReturnsFalse',
        (tester) async {
          final answers = <bool?>[];
          await openBoth(tester, const Size(360, 800), answers, typed: typed);
          expect(find.byType(BottomSheet), findsOneWidget);

          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          expect(answers, <bool?>[false]);
          expect(find.byType(BottomSheet), findsNothing);
        },
      );

      testWidgets(
        'Given${name}InACompactSheet_WhenTheBarrierIsTapped_ThenItReturnsFalse',
        (tester) async {
          final answers = <bool?>[];
          await openBoth(tester, const Size(360, 800), answers, typed: typed);

          await tester.tapAt(const Offset(180, 20));
          await tester.pumpAndSettle();

          expect(answers, <bool?>[false]);
          expect(find.byType(BottomSheet), findsNothing);
        },
      );

      for (final size in <Size>[const Size(360, 800), const Size(800, 600)]) {
        testWidgets(
          'Given${name}At${size.width.toInt()}_WhenOnATouchPlatform_ThenTheButtonsAreAtLeast48High',
          (tester) async {
            debugDefaultTargetPlatformOverride = TargetPlatform.android;
            addTearDown(() => debugDefaultTargetPlatformOverride = null);
            final answers = <bool?>[];
            await openBoth(tester, size, answers, typed: typed);

            final cancel = tester.getSize(
              find.widgetWithText(TextButton, 'Cancel'),
            );
            final confirm = tester.getSize(
              find.widgetWithText(
                FilledButton,
                typed ? 'Delete forever' : 'Revoke it',
              ),
            );

            // ignore: avoid_print
            print(
              'MEASURED $name ${size.width.toInt()}: '
              'cancel ${cancel.height}, confirm ${confirm.height}',
            );
            expect(cancel.height, greaterThanOrEqualTo(48));
            expect(confirm.height, greaterThanOrEqualTo(48));
          },
        );
      }
    }
  });
}
