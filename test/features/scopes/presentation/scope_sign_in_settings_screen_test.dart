import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/google_users/domain/google_user_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_sign_in_settings_screen.dart';
import 'package:heimdall_ui/shared/forms/unsaved_changes.dart';
import 'package:heimdall_ui/shared/widgets/failure_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockGoogleUserRepository extends Mock implements GoogleUserRepository {}

const _acme = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  googleSignInEnabled: true,
  registrationMode: RegistrationMode.inviteOnly,
  ownerIds: <String>['person-1'],
);

const _googleOff = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  registrationMode: RegistrationMode.inviteOnly,
  ownerIds: <String>['person-1'],
);

const _linked = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  emailVerificationUrl: 'https://acme.example/verify-email',
  passwordResetUrl: 'https://acme.example/password-reset',
);

const _sending = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  emailSenderAddress: 'moneta@acme.example',
  emailSenderName: 'Moneta',
);

const _open = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  selfRegistrationEnabled: true,
  registrationMode: RegistrationMode.openWithoutInvites,
  emailVerificationUrl: 'https://acme.example/verify-email',
);

/// Closed, with Google off and no links: nothing stops a mode being chosen.
const _closed = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
);

const _conflict = Failure(
  kind: FailureKind.conflict,
  errors: <String>['Turn off Google sign-in before closing registration.'],
);

const _deleted = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  isDeleted: true,
);

const Size _compact = Size(400, 900);
const Size _medium = Size(800, 900);
const Size _expanded = Size(1400, 900);

void main() {
  late _MockScopeRepository repository;
  late _MockGoogleUserRepository googleUsers;
  late InMemoryTokenStore store;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = _expanded,
    ThemeData? theme,
    int role = 1,
  }) async {
    router = GoRouter(
      initialLocation: '/scopes/scope-1/sign-in-settings',
      routes: <RouteBase>[
        GoRoute(
          path: '/scopes',
          builder: (context, state) => const Scaffold(body: Text('listing')),
        ),
        // Nested and guarded as the app's own router is (#156).
        GoRoute(
          path: '/scopes/:scopeId',
          builder: (context, state) => const Scaffold(body: Text('scope')),
          routes: <RouteBase>[
            GoRoute(
              path: 'sign-in-settings',
              builder: (context, state) => ScopeSignInSettingsScreen(
                scopeId: state.pathParameters['scopeId']!,
              ),
              onExit: confirmLeaveWithUnsavedChanges,
            ),
          ],
        ),
      ],
    );

    await pumpApp(
      tester,
      router: router,
      size: size,
      theme: theme,
      store: store,
      token: testToken(testJwt(role: role)),
      overrides: <Override>[
        scopeRepositoryProvider.overrideWithValue(repository),
        googleUserRepositoryProvider.overrideWithValue(googleUsers),
      ],
    );
  }

  void answerGetWith(Result<Scope> result) {
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => result);
  }

  /// Brings a control into view before tapping it.
  Future<void> tapAfterScrolling(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  void answerGoogleWith(Result<Scope> result) {
    when(
      () => repository.setGoogleSignIn(
        id: any(named: 'id'),
        enabled: any(named: 'enabled'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerCountWith(Result<int> result) {
    when(() => googleUsers.countIn(any())).thenAnswer((_) async => result);
  }

  void answerModeWith(Result<Scope> result) {
    when(
      () => repository.setRegistrationMode(
        id: any(named: 'id'),
        mode: any(named: 'mode'),
      ),
    ).thenAnswer((_) async => result);
  }

  /// Picks [mode] in whichever control the window shows.
  Future<void> choose(WidgetTester tester, RegistrationMode mode) =>
      tapAfterScrolling(tester, find.text(mode.label));

  void verifyNoModeWasSent() => verifyNever(
    () => repository.setRegistrationMode(
      id: any(named: 'id'),
      mode: any(named: 'mode'),
    ),
  );

  SegmentedButton<RegistrationMode> segments(WidgetTester tester) =>
      tester.widget<SegmentedButton<RegistrationMode>>(
        find.byType(SegmentedButton<RegistrationMode>),
      );

  SwitchListTile googleSwitch(WidgetTester tester) =>
      tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Google Sign-In'),
      );

  void answerLinksWith(Result<Scope> result) {
    when(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
        senderAddress: any(named: 'senderAddress'),
        senderName: any(named: 'senderName'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUpAll(() {
    registerFallbackValue(RegistrationMode.closed);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockScopeRepository();
    googleUsers = _MockGoogleUserRepository();
    store = InMemoryTokenStore();
    answerCountWith(const Success<int>(0));
  });

  testWidgets('GivenAScope_WhenOpened_ThenTheGoogleControlReflectsIt', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Google Sign-In'),
          )
          .value,
      isTrue,
    );
  });

  testWidgets('GivenGoogleSignInOff_WhenTurnedOn_ThenTheApiIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));
    answerGoogleWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    verify(() => repository.setGoogleSignIn(id: 'scope-1', enabled: true))
        .called(1);
  });

  // AF-15b — the accounts already in the scope are named before anything is
  // sent.
  testWidgets('GivenGoogleUsersPresent_WhenTurnedOff_ThenTheLossIsExplained', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(const Success<int>(3));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    expect(
      find.textContaining('3 Google accounts already in this scope'),
      findsOneWidget,
    );
  });

  testWidgets('GivenOneGoogleUser_WhenTurnedOff_ThenTheWarningIsSingular', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(const Success<int>(1));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    expect(
      find.textContaining('1 Google account already in this scope'),
      findsOneWidget,
    );
  });

  testWidgets('GivenTheWarning_WhenConfirmed_ThenTheApiIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(const Success<int>(3));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.setGoogleSignIn(id: 'scope-1', enabled: false))
        .called(1);
  });

  testWidgets('GivenTheWarning_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(const Success<int>(3));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(
      () => repository.setGoogleSignIn(
        id: any(named: 'id'),
        enabled: any(named: 'enabled'),
      ),
    );
  });

  // Nothing will stop working, so nothing needs explaining.
  testWidgets('GivenNoGoogleUsers_WhenTurnedOff_ThenNoWarningIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(const Success<int>(0));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    verify(() => repository.setGoogleSignIn(id: 'scope-1', enabled: false))
        .called(1);
  });

  // A count that cannot be read warns anyway rather than staying quiet.
  testWidgets('GivenAnUnreadableCount_WhenTurnedOff_ThenTheWarningStillShows', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerGoogleWith(const Success<Scope>(_googleOff));
    answerCountWith(
      const FailureResult<int>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    expect(find.text('Turn Google Sign-In off?'), findsOneWidget);
  });

  // AF-15a — the refusal is shown and the control stays where the API has it.
  testWidgets('GivenARefusedToggle_WhenAttempted_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));
    answerGoogleWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['That scope is not active.'],
        ),
      ),
    );
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(SwitchListTile, 'Google Sign-In'),
    );

    // Then
    expect(find.text('That scope is not active.'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Google Sign-In'),
          )
          .value,
      isFalse,
    );
  });

  // AF-12d — a deleted scope cannot be changed from here.
  testWidgets('GivenADeletedScope_WhenRendered_ThenTheControlIsDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Google Sign-In'),
          )
          .onChanged,
      isNull,
    );
  });

  // UI-41 step 1 — the four modes as one choice, the confirmed one selected.
  testWidgets('GivenAScope_WhenOpened_ThenItsWaysInAreShown', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_open));

    // When
    await pump(tester);

    // Then
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.openWithoutInvites,
    });
    for (final mode in RegistrationMode.values) {
      expect(find.text(mode.label), findsOneWidget);
    }
    expect(
      find.text(RegistrationMode.openWithoutInvites.description),
      findsOneWidget,
    );
    expect(find.text('https://acme.example/verify-email'), findsOneWidget);
  });

  testWidgets('GivenAnExpandedWindow_WhenOpened_ThenEachSegmentIsDescribed', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));

    // When
    await pump(tester);

    // Then
    final described = <String?>[
      for (final segment in segments(tester).segments) segment.tooltip,
    ];
    expect(described, <String>[
      for (final mode in RegistrationMode.values) mode.description,
    ]);
    expect(find.byType(RadioListTile<RegistrationMode>), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenAMediumWindow_WhenOpened_ThenTheModesAreSegmented', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));

    // When
    await pump(tester, size: mediumWindow);

    // Then
    expect(find.byType(SegmentedButton<RegistrationMode>), findsOneWidget);
    expect(find.byType(RadioListTile<RegistrationMode>), findsNothing);
    for (final mode in RegistrationMode.values) {
      expect(find.text(mode.label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenACompactWindow_WhenOpened_ThenTheModesAreRadios', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));

    // When
    await pump(tester, size: compactWindow);

    // Then
    expect(find.byType(SegmentedButton<RegistrationMode>), findsNothing);
    expect(find.byType(RadioListTile<RegistrationMode>), findsNWidgets(4));
    for (final mode in RegistrationMode.values) {
      expect(find.text(mode.label), findsOneWidget);
      expect(find.text(mode.description), findsOneWidget);
    }
    expect(
      tester
          .widget<RadioGroup<RegistrationMode>>(
            find.byType(RadioGroup<RegistrationMode>),
          )
          .groupValue,
      RegistrationMode.openWithoutInvites,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenACompactWindow_WhenARadioIsChosen_ThenTheApiIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_closed));
    answerModeWith(const Success<Scope>(_googleOff));
    await pump(tester, size: compactWindow);

    // When
    await choose(tester, RegistrationMode.inviteOnly);

    // Then
    verify(
      () => repository.setRegistrationMode(
        id: 'scope-1',
        mode: RegistrationMode.inviteOnly,
      ),
    ).called(1);
    expect(
      tester
          .widget<RadioGroup<RegistrationMode>>(
            find.byType(RadioGroup<RegistrationMode>),
          )
          .groupValue,
      RegistrationMode.inviteOnly,
    );
  });

  // AF-41b
  testWidgets('GivenClosed_WhenShown_ThenGoogleIsDisabledWithItsReason', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_closed));

    // When
    await pump(tester);

    // Then
    expect(googleSwitch(tester).onChanged, isNull);
    expect(
      find.text(
        "Open the scope's registration before enabling Google sign-in.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenAnOpenScope_WhenShown_ThenGoogleCanBeTurnedOn', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));

    // When
    await pump(tester);

    // Then
    expect(googleSwitch(tester).onChanged, isNotNull);
    expect(
      find.text(
        "Open the scope's registration before enabling Google sign-in.",
      ),
      findsNothing,
    );
  });

  // AF-41a
  testWidgets('GivenGoogleOn_WhenShown_ThenClosedIsDisabledWithItsReason', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    final enabled = <RegistrationMode, bool>{
      for (final segment in segments(tester).segments)
        segment.value: segment.enabled,
    };
    expect(enabled, <RegistrationMode, bool>{
      RegistrationMode.closed: false,
      RegistrationMode.inviteOnly: true,
      RegistrationMode.openWithInvites: true,
      RegistrationMode.openWithoutInvites: true,
    });
    expect(
      find.text('Turn off Google sign-in before closing registration.'),
      findsOneWidget,
    );
  });

  testWidgets('GivenGoogleOnInACompactWindow_WhenShown_ThenClosedIsDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: compactWindow);

    // Then
    final closed = tester.widget<RadioListTile<RegistrationMode>>(
      find.widgetWithText(RadioListTile<RegistrationMode>, 'Closed'),
    );
    expect(closed.enabled, isFalse);
    expect(
      find.text('Turn off Google sign-in before closing registration.'),
      findsOneWidget,
    );
  });

  testWidgets('GivenGoogleOff_WhenShown_ThenClosedCanBeChosen', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));

    // When
    await pump(tester);

    // Then
    expect(segments(tester).segments.first.enabled, isTrue);
    expect(
      find.text('Turn off Google sign-in before closing registration.'),
      findsNothing,
    );
  });

  // AF-41c — the state moved under the user: Google sign-in was turned on
  // elsewhere, so closing is refused with the API's words; the scope is read
  // again, and the switches show the truth.
  testWidgets('GivenAConflict_WhenTheModeIsSet_ThenTheApiMessageShows', (
    tester,
  ) async {
    // Given
    const googleTurnedOnElsewhere = Scope(
      id: 'scope-1',
      name: 'Acme',
      description: 'The first tenant',
      googleSignInEnabled: true,
      selfRegistrationEnabled: true,
      registrationMode: RegistrationMode.openWithoutInvites,
      emailVerificationUrl: 'https://acme.example/verify-email',
    );
    final reads = <Result<Scope>>[
      const Success<Scope>(_open),
      const Success<Scope>(googleTurnedOnElsewhere),
    ];
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) async => reads.removeAt(0));
    answerModeWith(const FailureResult<Scope>(_conflict));
    await pump(tester);
    expect(googleSwitch(tester).value, isFalse);

    // When
    await choose(tester, RegistrationMode.closed);
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pumpAndSettle();

    // Then
    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ErrorBanner),
        matching: find.text(
          'Turn off Google sign-in before closing registration.',
        ),
      ),
      findsOneWidget,
    );
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.openWithoutInvites,
    });
    expect(googleSwitch(tester).value, isTrue);
    expect(segments(tester).segments.first.enabled, isFalse);
  });

  // UI-41 step 3 — the control settles on the mode the API confirms.
  testWidgets('GivenAMode_WhenChosen_ThenTheConfirmedModeIsSelected', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));
    answerModeWith(
      const Success<Scope>(
        Scope(
          id: 'scope-1',
          name: 'Acme',
          description: 'The first tenant',
          registrationMode: RegistrationMode.openWithInvites,
          selfRegistrationEnabled: true,
          emailVerificationUrl: 'https://acme.example/verify-email',
        ),
      ),
    );
    await pump(tester);

    // When
    await choose(tester, RegistrationMode.openWithInvites);

    // Then
    verify(
      () => repository.setRegistrationMode(
        id: 'scope-1',
        mode: RegistrationMode.openWithInvites,
      ),
    ).called(1);
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.openWithInvites,
    });
    expect(
      find.text(RegistrationMode.openWithInvites.description),
      findsOneWidget,
    );
  });

  // UI-41 step 3 — both controls wait for the outstanding request.
  testWidgets('GivenAModeRequestInFlight_WhenShown_ThenBothControlsWait', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));
    final pending = Completer<Result<Scope>>();
    when(
      () => repository.setRegistrationMode(
        id: any(named: 'id'),
        mode: any(named: 'mode'),
      ),
    ).thenAnswer((_) => pending.future);
    await pump(tester);

    // When
    await choose(tester, RegistrationMode.openWithoutInvites);
    await tester.tap(find.widgetWithText(FilledButton, 'Open'));
    await tester.pump();

    // Then
    expect(segments(tester).onSelectionChanged, isNull);
    expect(googleSwitch(tester).onChanged, isNull);
    pending.complete(const Success<Scope>(_open));
    await tester.pumpAndSettle();
    expect(segments(tester).onSelectionChanged, isNotNull);
  });

  // AF-31f, as UI-41 step 2 keeps it.
  testWidgets(
    'GivenNoVerificationLink_WhenAnOpenModeIsChosen_ThenItAsksFirst',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_googleOff));
      await pump(tester);

      // When
      await choose(tester, RegistrationMode.openWithInvites);

      // Then
      expect(find.text('Open self-registration?'), findsOneWidget);
      expect(
        find.textContaining("link to Heimdall's default page"),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenTheOpenWarning_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));
    await pump(tester);
    await choose(tester, RegistrationMode.openWithoutInvites);

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNoModeWasSent();
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.inviteOnly,
    });
  });

  testWidgets('GivenTheOpenWarning_WhenConfirmed_ThenTheApiIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_googleOff));
    answerModeWith(const Success<Scope>(_open));
    await pump(tester);
    await choose(tester, RegistrationMode.openWithoutInvites);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Open'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.setRegistrationMode(
        id: 'scope-1',
        mode: RegistrationMode.openWithoutInvites,
      ),
    ).called(1);
  });

  testWidgets(
    'GivenAVerificationLink_WhenAnOpenModeIsChosen_ThenItDoesNotAsk',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_linked));
      answerModeWith(const Success<Scope>(_open));
      await pump(tester);

      // When
      await choose(tester, RegistrationMode.openWithoutInvites);

      // Then
      expect(find.text('Open self-registration?'), findsNothing);
      verify(
        () => repository.setRegistrationMode(
          id: 'scope-1',
          mode: RegistrationMode.openWithoutInvites,
        ),
      ).called(1);
    },
  );

  // Self-registration is already open, so nothing opens; and Open with
  // invites takes nothing away from Open without invites, so nothing asks.
  testWidgets(
    'GivenAnOpenModeWithNoLink_WhenTheOtherOpenModeIsChosen_ThenItDoesNotAsk',
    (tester) async {
      // Given
      const openWithoutInvites = Scope(
        id: 'scope-1',
        name: 'Acme',
        description: 'The first tenant',
        selfRegistrationEnabled: true,
        registrationMode: RegistrationMode.openWithoutInvites,
      );
      answerGetWith(const Success<Scope>(openWithoutInvites));
      answerModeWith(
        const Success<Scope>(
          Scope(
            id: 'scope-1',
            name: 'Acme',
            description: 'The first tenant',
            selfRegistrationEnabled: true,
            registrationMode: RegistrationMode.openWithInvites,
          ),
        ),
      );
      await pump(tester);

      // When
      await choose(tester, RegistrationMode.openWithInvites);

      // Then
      expect(find.byType(AlertDialog), findsNothing);
      verify(
        () => repository.setRegistrationMode(
          id: 'scope-1',
          mode: RegistrationMode.openWithInvites,
        ),
      ).called(1);
    },
  );

  // UI-41 step 2 — "any other choice sends at once".
  testWidgets('GivenNoVerificationLink_WhenInviteOnlyIsChosen_ThenItIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_closed));
    answerModeWith(const Success<Scope>(_googleOff));
    await pump(tester);

    // When
    await choose(tester, RegistrationMode.inviteOnly);

    // Then
    expect(find.byType(AlertDialog), findsNothing);
    verify(
      () => repository.setRegistrationMode(
        id: 'scope-1',
        mode: RegistrationMode.inviteOnly,
      ),
    ).called(1);
  });

  // AF-31g, as UI-41 step 2 keeps it.
  testWidgets('GivenAnOpenScope_WhenClosedIsChosen_ThenTheLossIsExplained', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));
    await pump(tester);

    // When
    await choose(tester, RegistrationMode.closed);

    // Then
    expect(find.text('Close registration?'), findsOneWidget);
    expect(find.textContaining('will not be able to finish'), findsOneWidget);
  });

  // AF-41d
  testWidgets('GivenTheCloseWarning_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));
    await pump(tester);
    await choose(tester, RegistrationMode.closed);

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNoModeWasSent();
  });

  testWidgets('GivenTheCloseWarning_WhenConfirmed_ThenTheApiIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_open));
    answerModeWith(const Success<Scope>(_closed));
    await pump(tester);
    await choose(tester, RegistrationMode.closed);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.setRegistrationMode(
        id: 'scope-1',
        mode: RegistrationMode.closed,
      ),
    ).called(1);
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.closed,
    });
  });

  // Ruling P9 — the confirmation names what the change takes away: leaving a
  // mode that opens self-registration strands pending sign-ups; leaving one
  // that accepts invitations stops pending invitations (the API does not
  // revoke them). Every scope here has a verification link, so the "no
  // verification link" question (AF-31f) never joins in.
  group('UI-41 step 2 — what each change takes away', () {
    const strandedSignUps =
        'People who have signed up but have not yet followed the link in '
        'their email will not be able to finish, and will need to sign up '
        'again once it reopens.';
    const stoppedInvitations =
        'Pending invitations stop working until invitations are accepted '
        'again.';
    const refused = 'New sign-ups will be refused.';
    const selfRegistrationCloses =
        'Self-registration will close: only people with an invitation code '
        'can sign up.';

    Scope at(RegistrationMode mode) => Scope(
      id: 'scope-1',
      name: 'Acme',
      description: 'The first tenant',
      selfRegistrationEnabled: mode.opensSelfRegistration,
      registrationMode: mode,
      emailVerificationUrl: 'https://acme.example/verify-email',
    );

    // (from, to) → null when it sends at once, else (title, message, label).
    const closed = RegistrationMode.closed;
    const inviteOnly = RegistrationMode.inviteOnly;
    const withInvites = RegistrationMode.openWithInvites;
    const withoutInvites = RegistrationMode.openWithoutInvites;
    const table =
        <(RegistrationMode, RegistrationMode), (String, String, String)?>{
          (closed, inviteOnly): null,
          (closed, withInvites): null,
          (closed, withoutInvites): null,
          (inviteOnly, closed): (
            'Close registration?',
            '$refused $stoppedInvitations',
            'Close',
          ),
          (inviteOnly, withInvites): null,
          (inviteOnly, withoutInvites): (
            'Change registration?',
            stoppedInvitations,
            'Change',
          ),
          (withInvites, closed): (
            'Close registration?',
            '$refused $strandedSignUps $stoppedInvitations',
            'Close',
          ),
          (withInvites, inviteOnly): (
            'Change registration?',
            '$selfRegistrationCloses $strandedSignUps',
            'Change',
          ),
          (withInvites, withoutInvites): (
            'Change registration?',
            stoppedInvitations,
            'Change',
          ),
          (withoutInvites, closed): (
            'Close registration?',
            '$refused $strandedSignUps',
            'Close',
          ),
          (withoutInvites, inviteOnly): (
            'Change registration?',
            '$selfRegistrationCloses $strandedSignUps',
            'Change',
          ),
          (withoutInvites, withInvites): null,
        };

    for (final MapEntry(key: (from, to), value: asked) in table.entries) {
      final outcome = asked == null ? 'ItIsSentAtOnce' : 'ItAsksWhatIsLost';
      String named(RegistrationMode mode) =>
          '${mode.name[0].toUpperCase()}${mode.name.substring(1)}';

      testWidgets('Given${named(from)}_When${named(to)}IsChosen_Then$outcome', (
        tester,
      ) async {
        // Given
        answerGetWith(Success<Scope>(at(from)));
        answerModeWith(Success<Scope>(at(to)));
        await pump(tester);

        // When
        await choose(tester, to);

        // Then
        if (asked case (final title, final message, final label)?) {
          expect(find.text(title), findsOneWidget);
          expect(find.text(message), findsOneWidget);
          verifyNoModeWasSent();
          await tester.tap(find.widgetWithText(FilledButton, label));
          await tester.pumpAndSettle();
        } else {
          expect(find.byType(AlertDialog), findsNothing);
        }
        verify(() => repository.setRegistrationMode(id: 'scope-1', mode: to))
            .called(1);
      });
    }

    testWidgets('GivenAChangeWarning_WhenCancelled_ThenNothingIsSent', (
      tester,
    ) async {
      // Given
      answerGetWith(Success<Scope>(at(withInvites)));
      await pump(tester);
      await choose(tester, inviteOnly);

      // When
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      // Then
      verifyNoModeWasSent();
      expect(segments(tester).selected, <RegistrationMode>{withInvites});
    });

    // Invite only → Open without invites with no verification link: both
    // questions at once. AF-31f's dialog stays as it is, with the loss
    // ahead of it.
    testWidgets(
      'GivenInviteOnlyWithNoLink_WhenOpenWithoutInvitesIsChosen_ThenOneDialogSaysBoth',
      (tester) async {
        // Given
        answerGetWith(const Success<Scope>(_googleOff));
        answerModeWith(const Success<Scope>(_open));
        await pump(tester);

        // When
        await choose(tester, withoutInvites);

        // Then
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Open self-registration?'), findsOneWidget);
        expect(
          find.text(
            '$stoppedInvitations Sign-up confirmation emails will link to '
            "Heimdall's default page, not your application's. Open "
            'self-registration anyway?',
          ),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Open'));
        await tester.pumpAndSettle();
        verify(
          () => repository.setRegistrationMode(
            id: 'scope-1',
            mode: withoutInvites,
          ),
        ).called(1);
      },
    );
  });

  // AF-31c / AF-41e
  testWidgets('GivenARefusedModeChange_WhenAttempted_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_linked));
    answerModeWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.forbidden,
          errors: <String>['You do not own this scope.'],
        ),
      ),
    );
    await pump(tester);

    // When
    await choose(tester, RegistrationMode.inviteOnly);

    // Then
    expect(find.text('You do not own this scope.'), findsOneWidget);
    expect(segments(tester).selected, <RegistrationMode>{
      RegistrationMode.closed,
    });
  });

  testWidgets('GivenEditedLinks_WhenSaved_ThenAllThreeAreSent', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const Success<Scope>(_linked));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://acme.example/verify-email',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password-reset link'),
      'https://acme.example/password-reset',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Invitation link'),
      '  https://acme.example/join  ',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: 'https://acme.example/password-reset',
        registrationInvitationUrl: 'https://acme.example/join',
      ),
    ).called(1);
    expect(find.text('Saved.'), findsOneWidget);
  });

  // AF-31e
  testWidgets('GivenARelativeLink_WhenSaved_ThenNothingIsSent', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      '/verify-email',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    expect(
      find.text('Enter a full link starting with https:// or http://.'),
      findsOneWidget,
    );
    verifyNever(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
      ),
    );
  });

  // FR-RG-06 — validated like the other two.
  testWidgets('GivenARelativeInvitationLink_WhenSaved_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Invitation link'),
      '/join',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    expect(
      find.text('Enter a full link starting with https:// or http://.'),
      findsOneWidget,
    );
    verifyNever(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
      ),
    );
  });

  testWidgets('GivenAnInvitationLink_WhenEdited_ThenItIsSeededWithItsHelp', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const Success<Scope>(
        Scope(
          id: 'scope-1',
          name: 'Acme',
          description: 'The first tenant',
          registrationMode: RegistrationMode.inviteOnly,
          registrationInvitationUrl: 'https://acme.example/join',
        ),
      ),
    );

    await pump(tester);
    expect(find.text('https://acme.example/join'), findsOneWidget);

    // When
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('https://acme.example/join'), findsOneWidget);
    expect(
      find.text("Invitation emails. Leave empty to use Heimdall's default."),
      findsOneWidget,
    );
  });

  // AF-31i — a mode change elsewhere on the screen answers with the same
  // links, and must not overwrite what the person is typing.
  testWidgets('GivenATypedInvitationLink_WhenTheModeChanges_ThenItIsKept', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_closed));
    answerModeWith(const Success<Scope>(_googleOff));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Invitation link'),
      'https://acme.example/join',
    );
    await tester.pumpAndSettle();

    // When
    await choose(tester, RegistrationMode.inviteOnly);

    // Then
    expect(find.text('https://acme.example/join'), findsOneWidget);
  });

  // AF-31e
  testWidgets('GivenAnOverlongLink_WhenSaved_ThenItIsReportedNotTruncated', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final overlong = 'https://acme.example/${'a' * 2050}';

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      overlong,
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    expect(find.text('Use at most 2048 characters.'), findsOneWidget);
    verifyNever(
      () => repository.setEmailLinks(
        id: any(named: 'id'),
        emailVerificationUrl: any(named: 'emailVerificationUrl'),
        passwordResetUrl: any(named: 'passwordResetUrl'),
        registrationInvitationUrl: any(named: 'registrationInvitationUrl'),
      ),
    );
  });

  // AF-31d
  testWidgets('GivenRefusedLinks_WhenSaved_ThenApiErrorsAndInputAreKept', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['The email link must be an absolute URL.'],
        ),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://acme.example/verify-email',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    expect(
      find.text('The email link must be an absolute URL.'),
      findsOneWidget,
    );
    expect(find.text('https://acme.example/verify-email'), findsOneWidget);
  });

  // AF-31i
  testWidgets('GivenANetworkFailureOnSave_WhenSaved_ThenRetryAndInputAreKept', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://acme.example/verify-email',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    expect(find.byType(RetryBanner), findsOneWidget);
    expect(find.byType(ErrorBanner), findsNothing);
    expect(find.text('https://acme.example/verify-email'), findsOneWidget);
  });

  testWidgets(
    'GivenAScopeWithASender_WhenTheSettingsOpen_ThenBothFieldsShowIt',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_sending));

      // When
      await pump(tester);

      // Then
      expect(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Sender address'),
          matching: find.text('moneta@acme.example'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Sender name'),
          matching: find.text('Moneta'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenAnEditedSender_WhenSaved_ThenTheSenderIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerLinksWith(const Success<Scope>(_sending));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sender address'),
      ' moneta@acme.example ',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sender name'),
      'Moneta',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: null,
        passwordResetUrl: null,
        registrationInvitationUrl: null,
        senderAddress: 'moneta@acme.example',
        senderName: 'Moneta',
      ),
    ).called(1);
  });

  // The API keeps a sender it is not sent, so an unchanged one is left out.
  testWidgets('GivenAnUnchangedSender_WhenLinksAreSaved_ThenNoSenderIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_sending));
    answerLinksWith(const Success<Scope>(_sending));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://acme.example/verify-email',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: 'https://acme.example/verify-email',
        passwordResetUrl: null,
        registrationInvitationUrl: null,
        senderAddress: null,
        senderName: null,
      ),
    ).called(1);
  });

  testWidgets('GivenAClearedSender_WhenSaved_ThenItIsSentEmpty', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_sending));
    answerLinksWith(const Success<Scope>(_closed));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sender address'),
      '',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sender name'),
      '',
    );
    await tester.pumpAndSettle();
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Save changes'),
    );

    // Then
    verify(
      () => repository.setEmailLinks(
        id: 'scope-1',
        emailVerificationUrl: null,
        passwordResetUrl: null,
        registrationInvitationUrl: null,
        senderAddress: '',
        senderName: '',
      ),
    ).called(1);
  });

  testWidgets(
    'GivenTheApiRefusesTheSender_WhenSaved_ThenTheMessageShowsUnderTheAddressField',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));
      answerLinksWith(
        const FailureResult<Scope>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['Heimdall may not send from this address.'],
          ),
        ),
      );
      await pump(tester);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      // When
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Sender address'),
        'someone@elsewhere.example',
      );
      await tester.pumpAndSettle();
      await tapAfterScrolling(
        tester,
        find.widgetWithText(FilledButton, 'Save changes'),
      );

      // Then
      expect(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Sender address'),
          matching: find.text('Heimdall may not send from this address.'),
        ),
        findsOneWidget,
      );
      expect(find.byType(ErrorBanner), findsNothing);
    },
  );

  // TH-71: only a System Admin may change a scope's sender.
  testWidgets('GivenAScopeAdmin_WhenEditing_ThenTheSenderFieldsAreReadOnly', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_sending));
    await pump(tester, role: 2);

    // When
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    TextField field(String label) => tester.widget<TextField>(
      find.descendant(
        of: find.widgetWithText(TextFormField, label),
        matching: find.byType(TextField),
      ),
    );
    expect(field('Sender address').readOnly, isTrue);
    expect(field('Sender name').readOnly, isTrue);
    expect(field('Verification link').readOnly, isFalse);
    expect(
      find.textContaining('Only a System Admin can change it.'),
      findsNWidgets(2),
    );
  });

  testWidgets('GivenEditedLinks_WhenCancelled_ThenTheSavedOnesReturn', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_linked));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://elsewhere.example/x',
    );

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Cancel'),
    );

    // Then
    expect(find.text('https://acme.example/verify-email'), findsOneWidget);
    expect(find.text('https://elsewhere.example/x'), findsNothing);
  });

  // AF-31b
  testWidgets('GivenADeletedScope_WhenOpened_ThenNothingCanChange', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme', description: '', isDeleted: true),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.textContaining('This scope is deleted.'), findsOneWidget);
    expect(segments(tester).onSelectionChanged, isNull);
    expect(find.text('Edit'), findsNothing);
  });

  // AF-31a
  testWidgets('GivenAMissingScope_WhenOpened_ThenNotFoundIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Scope not found'), findsOneWidget);
  });

  // AF-31h
  testWidgets('GivenATransportFailure_WhenOpened_ThenRetryIsOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.byType(RetryBanner), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
  });

  testWidgets('GivenACompactWindow_WhenRendered_ThenTheSettingsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: _compact);

    // Then
    expect(find.text('Registration'), findsOneWidget);
    expect(find.text('Invitation link'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenAMediumWindow_WhenRendered_ThenTheSettingsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: _medium);

    // Then
    expect(find.text('Registration'), findsOneWidget);
    expect(find.text('Invitation link'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenTheDarkTheme_WhenRendered_ThenTheSettingsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.text('Email links'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenTheDarkThemeInACompactWindow_WhenRendered_ThenItFits', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: compactWindow, theme: buildDarkTheme());

    // Then
    expect(find.byType(RadioListTile<RegistrationMode>), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  test('GivenScopeSettings_WhenSummarised_ThenEachIsNamed', () {
    // Given / When
    final summary = signInSettingsSummary(_open);

    // Then
    expect(summary, 'Google off · Open without invites · Custom email links');
  });

  test('GivenOnlyAnInvitationLink_WhenSummarised_ThenTheLinksAreCustom', () {
    // Given
    const scope = Scope(
      id: 'scope-1',
      name: 'Acme',
      description: '',
      registrationMode: RegistrationMode.inviteOnly,
      registrationInvitationUrl: 'https://acme.example/join',
    );

    // When
    final summary = signInSettingsSummary(scope);

    // Then
    expect(summary, 'Google off · Invite only · Custom email links');
  });

  // #156 — Android's Back is a way off the screen too.
  testWidgets('GivenAnUnsavedEdit_WhenSystemBackIsPressed_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Verification link'),
      'https://acme.example/verify-email',
    );
    await tester.pumpAndSettle();

    // When
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.text('scope'), findsOneWidget);
  });

  testWidgets(
    'GivenASuspendedScope_WhenAScopeAdminOpensSettings_ThenTheyAreLockedAndEditIsHidden',
    (tester) async {
      // Given
      answerGetWith(
        const Success<Scope>(
          Scope(
            id: 'scope-1',
            name: 'Acme',
            description: '',
            customerAccountSuspended: true,
          ),
        ),
      );

      // When
      await pump(tester, role: 2);

      // Then
      expect(
        find.textContaining("This scope's account is suspended"),
        findsOne,
      );
      expect(find.text('Edit'), findsNothing);
      expect(googleSwitch(tester).onChanged, isNull);
    },
  );
}
