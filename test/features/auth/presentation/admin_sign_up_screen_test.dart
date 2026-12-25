import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/entry/entry_link.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/presentation/admin_sign_up_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/auth_heading.dart';
import 'package:heimdall_ui/features/auth/presentation/login_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/shared/widgets/page_title.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// Google's half, faked: offered by the platform, so only the page decides
/// that it is not shown.
class _FakeGoogleSignInGateway implements GoogleSignInGateway {
  @override
  GoogleSignInAvailability get availability =>
      GoogleSignInAvailability.interactive;

  @override
  Future<void> initialize() async {}

  @override
  Stream<GoogleIdTokenObtained> get idTokens =>
      const Stream<GoogleIdTokenObtained>.empty();

  @override
  Future<GoogleSignInAttempt> obtainIdToken() async =>
      const GoogleIdTokenObtained('google-id-token');

  @override
  Future<void> signOut() async {}
}

const String _scopeId = '6f1d3a00-0000-0000-0000-0000000000aa';
const String _code = 'ABCD-EFGH-JKMN-PQRS';
const String _title = 'Create your administrator account';
const String _closed = 'Sign-up is closed.';

// Google is configured: the page still offers no Google sign-up (FR-RG-17).
const AppConfig _withGoogle = AppConfig(
  apiBaseUrl: 'http://localhost:8080',
  googleClientId: 'client-id.apps.googleusercontent.com',
);

void main() {
  late _MockAuthRepository repository;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String? scopeId,
    String? entryCode,
    Size size = compactWindow,
    ThemeData? theme,
    double? textScale,
  }) => pumpApp(
    tester,
    size: size,
    theme: theme,
    textScale: textScale,
    overrides: <Override>[
      appConfigProvider.overrideWithValue(_withGoogle),
      authRepositoryProvider.overrideWithValue(repository),
      scopeSourceProvider.overrideWithValue(FixedScopeSource(scopeId)),
      googleSignInGatewayProvider.overrideWithValue(_FakeGoogleSignInGateway()),
      entryLinkProvider.overrideWith(
        () => EntryLinkController(EntryLink(invitationCode: entryCode)),
      ),
    ],
    routerFor: (container) => GoRouter(
      initialLocation: '/admin-sign-up',
      routes: <RouteBase>[
        GoRoute(
          path: '/admin-sign-up',
          builder: (context, state) => AdminSignUpScreen(
            initialCode: container.read(entryLinkProvider).invitationCode,
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
      ],
    ),
  );

  void answerModeWith(Result<RegistrationMode> result) {
    when(() => repository.registrationMode(scopeId: any(named: 'scopeId')))
        .thenAnswer((_) async => result);
  }

  void answerCheckWith(InvitationCodeCheck check) {
    when(
      () => repository.checkInvitationCode(
        code: any(named: 'code'),
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer((_) async => Success<InvitationCodeCheck>(check));
  }

  void answerRegisterAdminWith(Future<Result<void>> Function() answer) {
    when(
      () => repository.registerAdmin(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) => answer());
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> fill(WidgetTester tester, {String code = _code}) async {
    await tester.enterText(field('Name'), 'Grace Hopper');
    await tester.enterText(field('Email'), 'grace@example.com');
    await tester.enterText(field('Password'), 'long-enough');
    await tester.enterText(field('Confirm password'), 'long-enough');
    await tester.enterText(field('Invitation code'), code);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  setUp(() {
    repository = _MockAuthRepository();
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );
    answerCheckWith(const InvitationCodeCheck(valid: true));
  });

  testWidgets('GivenTheForm_WhenOpened_ThenItsTitleIsAnAuthHeading', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    // The heading that steps down where its display size would take three
    // lines on a phone, as this long one does.
    expect(find.widgetWithText(AuthHeading, _title), findsOneWidget);
  });

  testWidgets('GivenHeimdallInviteOnly_WhenOpened_ThenTheFormIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(find.text(_title), findsOneWidget);
    expect(PageTitle.currentLabel, contains(_title));
    for (final label in <String>[
      'Name',
      'Email',
      'Password',
      'Confirm password',
      'Invitation code',
    ]) {
      expect(field(label), findsOneWidget, reason: label);
    }
    expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);
    verify(() => repository.registrationMode()).called(1);
  });

  // The calling application's scope has nothing to do with Heimdall's own
  // sign-up: Heimdall's mode is the one read.
  testWidgets('GivenACallingScope_WhenOpened_ThenHeimdallsModeIsRead', (
    tester,
  ) async {
    // Given / When
    await pump(tester, scopeId: _scopeId);

    // Then
    verify(() => repository.registrationMode()).called(1);
    verifyNever(() => repository.registrationMode(scopeId: _scopeId));
  });

  // FR-RG-17 — no Google sign-up, even where Google sign-in is configured.
  testWidgets('GivenGoogleConfigured_WhenOpened_ThenGoogleIsNotOffered', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(find.text('Continue with Google'), findsNothing);
  });

  // AF-44a.
  testWidgets('GivenHeimdallClosed_WhenOpened_ThenSignUpIsClosed', (
    tester,
  ) async {
    // Given
    answerModeWith(const Success<RegistrationMode>(RegistrationMode.closed));

    // When
    await pump(tester);

    // Then
    expect(find.text(_closed), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Create account'), findsNothing);
  });

  testWidgets('GivenHeimdallClosed_WhenBackIsTapped_ThenSignInOpens', (
    tester,
  ) async {
    // Given
    answerModeWith(const Success<RegistrationMode>(RegistrationMode.closed));
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Back to sign in'));
    await tester.pumpAndSettle();

    // Then
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('GivenAnUnreachableApi_WhenOpened_ThenRetryReadsTheModeAgain', (
    tester,
  ) async {
    // Given
    answerModeWith(
      const FailureResult<RegistrationMode>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    await pump(tester);
    expect(find.byType(TextFormField), findsNothing);
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    // Then
    expect(field('Invitation code'), findsOneWidget);
  });

  // FR-RG-12, FR-RG-16 — the link's code fills the field once and is checked
  // against Heimdall, which is named by naming no scope.
  testWidgets('GivenAnEntryCode_WhenOpened_ThenCheckedAgainstHeimdall', (
    tester,
  ) async {
    // Given / When
    final container = await pump(tester, scopeId: _scopeId, entryCode: _code);

    // Then
    expect(find.text(_code), findsOneWidget);
    expect(find.text('Valid invitation'), findsOneWidget);
    verify(() => repository.checkInvitationCode(code: _code)).called(1);
    verifyNever(
      () => repository.checkInvitationCode(
        code: any(named: 'code'),
        scopeId: _scopeId,
      ),
    );
    expect(container.read(entryLinkProvider).invitationCode, isNull);
  });

  // AF-44b — the field says so, and the API still decides.
  testWidgets('GivenAnInvalidCode_WhenChecked_ThenTheFieldSaysSo', (
    tester,
  ) async {
    // Given
    answerCheckWith(const InvitationCodeCheck(valid: false));
    await pump(tester);

    // When
    await tester.enterText(field('Invitation code'), _code);
    await tester.pumpAndSettle();

    // Then
    expect(find.text('This invitation code is not valid.'), findsOneWidget);
  });

  // UI-44 steps 3 and 4.
  testWidgets('GivenAnAcceptedSignUp_WhenSubmitted_ThenSignInSaysItIsReady', (
    tester,
  ) async {
    // Given
    answerRegisterAdminWith(() async => const Success<void>(null));
    await pump(tester);
    await fill(tester, code: '  abcd efgh-jkmn-pqrs ');

    // When
    await submit(tester);

    // Then
    verify(
      () => repository.registerAdmin(
        name: 'Grace Hopper',
        email: 'grace@example.com',
        password: 'long-enough',
        invitationCode: 'abcd efgh-jkmn-pqrs',
      ),
    ).called(1);
    verifyNever(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    );
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('Your account is ready. You can sign in now.'),
      findsOneWidget,
    );
  });

  // UI-44 step 3 — once however often it is tapped.
  testWidgets('GivenASubmitInFlight_WhenTappedAgain_ThenOneRequestIsSent', (
    tester,
  ) async {
    // Given
    final pending = Completer<Result<void>>();
    answerRegisterAdminWith(() => pending.future);
    await pump(tester);
    await fill(tester);
    final button = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(button);

    // When
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pump();

    // Then
    verify(
      () => repository.registerAdmin(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).called(1);
    pending.complete(const Success<void>(null));
    await tester.pumpAndSettle();
  });

  // AF-44b, AF-44c, AF-44d — the API's own words, as they came.
  for (final refusal in <Failure>[
    const Failure(
      kind: FailureKind.validation,
      errors: <String>['This invitation code is not valid.'],
    ),
    const Failure(kind: FailureKind.forbidden, errors: <String>[_closed]),
    const Failure(
      kind: FailureKind.conflict,
      errors: <String>['This address already has an administrator account.'],
    ),
    const Failure(
      kind: FailureKind.rateLimited,
      errors: <String>['Too many registration attempts.'],
      retryAfter: Duration(seconds: 30),
    ),
  ]) {
    testWidgets(
      'GivenARefusal_WhenSubmitted_ThenTheApiMessageIsShown ${refusal.kind.name}',
      (tester) async {
        // Given
        answerRegisterAdminWith(() async => FailureResult<void>(refusal));
        await pump(tester);
        await fill(tester);

        // When
        await submit(tester);

        // Then
        expect(find.text(refusal.errors.single), findsWidgets);
        expect(find.byType(AdminSignUpScreen), findsOneWidget);
        expect(find.text('Grace Hopper'), findsOneWidget);
        if (refusal.kind == FailureKind.rateLimited) {
          expect(find.text('Try again in 30 seconds.'), findsOneWidget);
        }
      },
    );
  }

  // AF-44e — as AF-43f: nothing was refused, so Retry resends.
  testWidgets('GivenATransportFailure_WhenSubmitted_ThenRetryResends', (
    tester,
  ) async {
    // Given
    var calls = 0;
    answerRegisterAdminWith(
      () async => calls++ == 0
          ? const FailureResult<void>(
              Failure(kind: FailureKind.network, errors: <String>[]),
            )
          : const Success<void>(null),
    );
    await pump(tester);
    await fill(tester);
    await submit(tester);
    expect(find.text(kUnreachableMessage), findsOneWidget);

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    // Then
    expect(calls, 2);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  for (final (name, size) in <(String, Size)>[
    ('compact', compactWindow),
    ('medium', mediumWindow),
    ('expanded', expandedWindow),
  ]) {
    testWidgets('GivenA${name}Window_WhenOpened_ThenTheFormIsShown', (
      tester,
    ) async {
      // Given / When
      await pump(tester, size: size);

      // Then
      expect(find.text(_title), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('GivenDarkTheme_WhenOpened_ThenTheFormIsShown', (tester) async {
    // Given / When
    await pump(tester, theme: buildDarkTheme(), entryCode: _code);

    // Then
    expect(find.text('Valid invitation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenLargeText_WhenOpenedCompact_ThenNothingOverflows', (
    tester,
  ) async {
    // Given / When
    await pump(tester, textScale: 2, entryCode: _code);

    // Then
    expect(find.byType(TextFormField), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenLargeText_WhenClosedCompact_ThenNothingOverflows', (
    tester,
  ) async {
    // Given
    answerModeWith(const Success<RegistrationMode>(RegistrationMode.closed));

    // When
    await pump(tester, textScale: 2);

    // Then
    expect(find.text(_closed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
