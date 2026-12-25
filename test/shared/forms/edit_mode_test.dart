import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/shared/forms/edit_mode.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    required bool editing,
    bool mayEdit = true,
    bool saving = false,
    bool canSave = false,
    ThemeData? theme,
  }) async {
    final calls = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => EditableSection(
              title: 'Details',
              editing: editing,
              mayEdit: mayEdit,
              saving: saving,
              canSave: canSave,
              onEdit: () => calls.add('edit'),
              onCancel: () => calls.add('cancel'),
              onSave: () => calls.add('save'),
              child: TextField(
                readOnly: !editing,
                decoration: recordFieldDecoration(
                  context,
                  label: 'Name',
                  editing: editing,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return calls;
  }

  testWidgets('GivenViewMode_WhenRendered_ThenOnlyEditIsOffered', (
    tester,
  ) async {
    // Given
    final calls = await pump(tester, editing: false);

    // When
    await tester.tap(find.text('Edit'));

    // Then
    expect(calls, <String>['edit']);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('GivenARecordTheCallerMayNotChange_WhenRendered_ThenNoEdit', (
    tester,
  ) async {
    // Given
    await pump(tester, editing: false, mayEdit: false);

    // Then
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('GivenEditModeWithNoChange_WhenRendered_ThenSaveIsExplained', (
    tester,
  ) async {
    // Given
    await pump(tester, editing: true);

    // Then
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save changes'),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('No changes to save yet.'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('GivenEditModeWithAChange_WhenSaved_ThenSaveIsCalled', (
    tester,
  ) async {
    // Given
    final calls = await pump(tester, editing: true, canSave: true);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));

    // Then
    expect(calls, <String>['save', 'cancel']);
    expect(find.text('No changes to save yet.'), findsNothing);
  });

  testWidgets('GivenASaveInFlight_WhenRendered_ThenBothControlsWait', (
    tester,
  ) async {
    // Given
    await pump(tester, editing: true, saving: true, canSave: true);

    // Then
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Cancel'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenViewMode_WhenAFieldIsDecorated_ThenItHasNoCounter', (
    tester,
  ) async {
    // Given
    await pump(tester, editing: false);

    // When
    final decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;

    // Then
    expect(decoration.counterText, '');
    expect(decoration.filled, isTrue);
  });

  testWidgets(
    'GivenViewModeUnderTheAppTheme_WhenAFieldIsAtRest_ThenItDrawsNoOutline',
    (tester) async {
      // Given
      await pump(tester, editing: false, theme: buildLightTheme());

      // When
      final decoration = tester
          .widget<TextField>(find.byType(TextField))
          .decoration!;

      // Then
      // The theme outlines every enabled field; a value in view mode is not
      // an input, so at rest it overrides each state the theme draws.
      for (final border in <InputBorder?>[
        decoration.border,
        decoration.enabledBorder,
        decoration.disabledBorder,
      ]) {
        expect(border?.borderSide, BorderSide.none);
      }
      // On the section's card, in the card's own tone.
      final context = tester.element(find.byType(TextField));
      expect(decoration.fillColor, Theme.of(context).cardTheme.color);
    },
  );

  testWidgets(
    'GivenViewModeUnderTheAppTheme_WhenAFieldHasKeyboardFocus_ThenItShowsTheThemesFocusedBorder',
    (tester) async {
      // Given
      await pump(tester, editing: false, theme: buildLightTheme());

      // When
      // A read-only field is still reached with Tab.
      await tester.showKeyboard(find.byType(TextField));
      await tester.pumpAndSettle();

      // Then
      final decorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(decorator.isFocused, isTrue);
      final context = tester.element(find.byType(TextField));
      final theme = Theme.of(context).inputDecorationTheme;
      final drawn = decorator.decoration.applyDefaults(theme).focusedBorder;
      expect(drawn, theme.focusedBorder);
      expect(drawn?.borderSide.style, BorderStyle.solid);
    },
  );

  testWidgets(
    'GivenEditModeOnTheDesktop_WhenRendered_ThenCancelAndSaveAreTheSameHeight',
    (tester) async {
      // Given
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      // When
      await pump(tester, editing: true, theme: buildLightTheme());

      // Then
      // The drawn buttons, inside the tap targets that pad both to 48.
      double drawn(Finder button) => tester
          .getSize(
            find.descendant(of: button, matching: find.byType(Material)).first,
          )
          .height;
      expect(
        drawn(find.widgetWithText(OutlinedButton, 'Cancel')),
        drawn(find.widgetWithText(FilledButton, 'Save changes')),
      );
    },
  );

  for (final editing in <bool>[false, true]) {
    final mode = editing ? 'EditMode' : 'ViewMode';

    testWidgets(
      'GivenAWideWindowIn${mode}_WhenASectionIsShown_ThenItsFieldIsAtMostFormMaxAtTheCardsContentEdge',
      (tester) async {
        // Given
        useWindow(tester, const Size(1440, 900));

        // When
        await pump(tester, editing: editing, theme: buildLightTheme());

        // Then
        // The card spans the page's column; the fields in it are a form's
        // width, at the start of the card's content.
        final card = tester.getRect(
          find
              .descendant(
                of: find.byType(Card),
                matching: find.byType(Material),
              )
              .first,
        );
        final field = tester.getRect(find.byType(TextField));
        expect(card.width, greaterThan(BifrostSizes.formMax));
        expect(field.width, BifrostSizes.formMax);
        expect(field.left, card.left + BifrostSpace.s16);
      },
    );
  }

  testWidgets(
    'GivenAPhone_WhenASectionIsShown_ThenItsFieldFillsTheCardsContent',
    (tester) async {
      // Given
      useWindow(tester, const Size(360, 800));

      // When
      await pump(tester, editing: true, theme: buildLightTheme());

      // Then
      final card = tester.getRect(
        find
            .descendant(of: find.byType(Card), matching: find.byType(Material))
            .first,
      );
      final field = tester.getRect(find.byType(TextField));
      expect(field.left, card.left + BifrostSpace.s16);
      expect(field.width, card.width - 2 * BifrostSpace.s16);
    },
  );
}
