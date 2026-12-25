import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/system_settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockSystemSettingsRepository extends Mock
    implements SystemSettingsRepository {}

const _refused = Failure(
  kind: FailureKind.forbidden,
  errors: <String>['Sign-up cannot be changed right now.'],
);

void main() {
  late _MockSystemSettingsRepository repository;
  late InMemoryTokenStore store;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = expandedWindow,
    ThemeData? theme,
  }) async {
    router = GoRouter(
      initialLocation: '/system-settings',
      routes: <RouteBase>[
        GoRoute(
          path: '/system-settings',
          builder: (context, state) => const SystemSettingsScreen(),
        ),
        GoRoute(
          path: '/system-settings/invitations',
          builder: (context, state) =>
              const Scaffold(body: Text('invitations page')),
        ),
        GoRoute(
          path: '/system-settings/customer-accounts',
          builder: (context, state) =>
              const Scaffold(body: Text('customer accounts page')),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      size: size,
      theme: theme,
      store: store,
      token: testToken(testJwt(role: 1)),
      overrides: <Override>[
        systemSettingsRepositoryProvider.overrideWithValue(repository),
      ],
    );
  }

  void answerModeIs(RegistrationMode mode) {
    when(() => repository.registrationMode())
        .thenAnswer((_) async => Success(mode));
  }

  void answerSetWith(Result<RegistrationMode> result) {
    when(() => repository.setRegistrationMode(any()))
        .thenAnswer((_) async => result);
  }

  SegmentedButton<RegistrationMode> segments(WidgetTester tester) =>
      tester.widget<SegmentedButton<RegistrationMode>>(
        find.byType(SegmentedButton<RegistrationMode>),
      );

  setUpAll(() {
    registerFallbackValue(RegistrationMode.closed);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockSystemSettingsRepository();
    store = InMemoryTokenStore();
  });

  testWidgets(
    'GivenInviteOnly_WhenShownExpanded_ThenOnlyTheTwoHeimdallModesAreOffered',
    (tester) async {
      // Given
      answerModeIs(RegistrationMode.inviteOnly);

      // When
      await pump(tester);

      // Then
      expect(find.text('Heimdall sign-up'), findsOneWidget);
      expect(segments(tester).segments.map((s) => s.value), <RegistrationMode>[
        RegistrationMode.closed,
        RegistrationMode.inviteOnly,
      ]);
      expect(segments(tester).selected, <RegistrationMode>{
        RegistrationMode.inviteOnly,
      });
      expect(find.text('Open with invites'), findsNothing);
      expect(find.text('Open without invites'), findsNothing);
    },
  );

  testWidgets('GivenClosed_WhenShownCompact_ThenARadioListSelectsIt', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.closed);

    // When
    await pump(tester, size: compactWindow);

    // Then
    expect(find.byType(RadioListTile<RegistrationMode>), findsNWidgets(2));
    final group = tester.widget<RadioGroup<RegistrationMode>>(
      find.byType(RadioGroup<RegistrationMode>),
    );
    expect(group.groupValue, RegistrationMode.closed);
    expect(find.text('Open with invites'), findsNothing);
  });

  testWidgets(
    'GivenClosed_WhenShownCompact_ThenHeimdallsOwnDescriptionsAreShown',
    (tester) async {
      // Given
      answerModeIs(RegistrationMode.closed);

      // When
      await pump(tester, size: compactWindow);

      // Then
      expect(
        find.text('Only System Admins add administrators.'),
        findsOneWidget,
      );
      expect(
        find.text('Administrators join with an invitation code.'),
        findsOneWidget,
      );
      expect(find.textContaining('scope'), findsNothing);
    },
  );

  testWidgets(
    'GivenClosed_WhenShownExpanded_ThenHeimdallsOwnDescriptionsAreShown',
    (tester) async {
      // Given
      answerModeIs(RegistrationMode.closed);

      // When
      await pump(tester);

      // Then
      expect(
        find.text('Only System Admins add administrators.'),
        findsOneWidget,
      );
      expect(segments(tester).segments.map((s) => s.tooltip), <String>[
        'Only System Admins add administrators.',
        'Administrators join with an invitation code.',
      ]);
      expect(find.textContaining('scope'), findsNothing);
    },
  );

  testWidgets('GivenInviteOnly_WhenShownMedium_ThenSegmentsAreUsed', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);

    // When
    await pump(tester, size: mediumWindow);

    // Then
    expect(find.byType(SegmentedButton<RegistrationMode>), findsOneWidget);
  });

  testWidgets('GivenInviteOnly_WhenShownInTheDarkTheme_ThenItRenders', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.text('Heimdall sign-up'), findsOneWidget);
    expect(find.text('Invitations'), findsOneWidget);
  });

  testWidgets('GivenInviteOnly_WhenShown_ThenTheInvitationsTileIsOffered', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(ListTile, 'Invitations'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Invitations'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/system-settings/invitations',
    );
  });

  testWidgets('GivenClosed_WhenShown_ThenTheInvitationsTileIsNot', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.closed);

    // When
    await pump(tester);

    // Then
    expect(find.text('Invitations'), findsNothing);
  });

  testWidgets('GivenInviteOnly_WhenClosedIsChosen_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);
    await pump(tester);

    // When
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();

    // Then
    expect(
      find.text(
        'Nobody can sign up to Heimdall until you reopen it. Pending '
        'invitations stop working.',
      ),
      findsOneWidget,
    );
    verifyNever(() => repository.setRegistrationMode(any()));
  });

  testWidgets('GivenTheWarning_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);
    await pump(tester);
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.setRegistrationMode(any()));
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.inviteOnly,
    });
  });

  testWidgets('GivenTheWarning_WhenConfirmed_ThenClosedIsSentAndShown', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);
    answerSetWith(const Success(RegistrationMode.closed));
    await pump(tester);
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.setRegistrationMode(RegistrationMode.closed))
        .called(1);
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.closed,
    });
    expect(find.text('Invitations'), findsNothing);
  });

  testWidgets('GivenClosed_WhenInviteOnlyIsChosen_ThenItIsSentAtOnce', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.closed);
    answerSetWith(const Success(RegistrationMode.inviteOnly));
    await pump(tester);

    // When
    await tester.tap(find.text('Invite only'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.setRegistrationMode(RegistrationMode.inviteOnly))
        .called(1);
    expect(find.text('Invitations'), findsOneWidget);
  });

  testWidgets('GivenARefusedChange_WhenConfirmed_ThenTheApiMessageIsShown', (
    tester,
  ) async {
    // Given
    answerModeIs(RegistrationMode.inviteOnly);
    answerSetWith(const FailureResult(_refused));
    await pump(tester);
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Sign-up cannot be changed right now.'), findsOneWidget);
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.inviteOnly,
    });
  });

  testWidgets('GivenTheModeCannotBeRead_WhenShown_ThenItCanBeRetried', (
    tester,
  ) async {
    // Given
    when(() => repository.registrationMode())
        .thenAnswer((_) async => const FailureResult(_refused));

    // When
    await pump(tester);

    // Then
    expect(find.text('Sign-up cannot be changed right now.'), findsWidgets);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'GivenASystemAdmin_WhenShown_ThenTheCustomerAccountsTileOpensTheList',
    (tester) async {
      // Given
      answerModeIs(RegistrationMode.closed);
      await pump(tester);

      // When
      await tester.tap(find.widgetWithText(ListTile, 'Customer accounts'));
      await tester.pumpAndSettle();

      // Then
      expect(
        router.routeInformationProvider.value.uri.path,
        '/system-settings/customer-accounts',
      );
    },
  );

  testWidgets(
    'GivenAWideWindow_WhenShown_ThenTheSettingsStartUnderTheTitleAndTheChoiceIsAFormsWidth',
    (tester) async {
      // Given
      answerModeIs(RegistrationMode.inviteOnly);

      // When
      await pump(tester, size: const Size(1440, 900));

      // Then
      // Like its sibling pages, the column starts under the page title rather
      // than sitting centred, and is at most a reading page's width.
      final title = tester.getTopLeft(find.text('System settings').last).dx;
      final card = tester.getRect(find.byType(Card).first);
      expect(card.left, title);
      expect(card.width, lessThanOrEqualTo(BifrostSizes.readingMax));
      expect(
        tester.getSize(find.byType(SegmentedButton<RegistrationMode>)).width,
        lessThanOrEqualTo(BifrostSizes.formMax),
      );
    },
  );
}
