import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/presentation/login_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/shared/navigation/public_home.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../../../support/idle_expiry_timer.dart';
import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// Google's half, faked. No test reaches Google's SDK, for the same reason
/// none reaches the network.
class _FakeGoogleSignInGateway implements GoogleSignInGateway {
  _FakeGoogleSignInGateway(this.availability);

  @override
  final GoogleSignInAvailability availability;

  @override
  Future<void> initialize() async {}

  @override
  Stream<GoogleIdTokenObtained> get idTokens =>
      const Stream<GoogleIdTokenObtained>.empty();

  @override
  Future<GoogleSignInAttempt> obtainIdToken() async =>
      const GoogleSignInCancelled();

  @override
  Future<void> signOut() async {}
}

/// A token whose payload names a User, which is all the screen's flows need.
final String _jwt = testJwt(sub: 'id', email: 'a@b.c', role: 3);

void main() {
  late _MockAuthRepository repository;
  late InMemoryTokenStore store;

  const withoutGoogle = AppConfig(apiBaseUrl: 'http://localhost:8080');
  const withGoogle = AppConfig(
    apiBaseUrl: 'http://localhost:8080',
    googleClientId: 'client-id.apps.googleusercontent.com',
  );

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    ThemeData? theme,
    AppConfig config = withoutGoogle,
    GoogleSignInAvailability google = GoogleSignInAvailability.interactive,
    String? scopeId,
    List<Override> overrides = const <Override>[],
  }) async {
    useWindow(tester, size);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appConfigProvider.overrideWithValue(config),
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(FixedScopeSource(scopeId)),
          tokenStoreProvider.overrideWithValue(store),
          sessionExpiryTimerProvider.overrideWithValue(idleExpiryTimer),
          googleSignInGatewayProvider.overrideWithValue(
            _FakeGoogleSignInGateway(google),
          ),
          ...overrides,
        ],
        child: MaterialApp(
          theme: theme ?? buildLightTheme(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fillAndSubmit(
    WidgetTester tester, {
    String email = 'a@b.c',
    String password = 'secret',
  }) async {
    await tester.enterText(find.byType(TextFormField).first, email);
    await tester.enterText(find.byType(TextFormField).last, password);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repository = _MockAuthRepository();
    store = InMemoryTokenStore();
  });

  testWidgets(
    'GivenLoginScreen_WhenSubmittedWithValidInput_ThenControllerIsCalled',
    (tester) async {
      // Given
      when(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => Success<LoginOutcome>(
          LoggedIn(AuthToken(value: _jwt, expiresAt: DateTime.utc(2030))),
        ),
      );
      await pump(tester);

      // When
      await fillAndSubmit(tester);

      // Then
      verify(
        () => repository.login(
          email: 'a@b.c',
          password: 'secret',
          scopeId: any(named: 'scopeId'),
        ),
      ).called(1);
    },
  );

  // Password managers fill a login form only when the username and password
  // share one autofill context; on the web each field is otherwise its own form.
  testWidgets(
    'GivenLoginScreen_WhenRendered_ThenCredentialsShareOneAutofillGroup',
    (tester) async {
      // Given
      await pump(tester);

      // When
      final groups = tester
          .elementList(find.byType(EditableText))
          .map(AutofillGroup.maybeOf)
          .toList();

      // Then
      expect(groups, hasLength(2));
      expect(groups.first, isNotNull);
      expect(groups.last, same(groups.first));
    },
  );

  // AF-01a — invalid credentials.
  testWidgets('GivenRejectedLogin_WhenRendered_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<LoginOutcome>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['Invalid email or password.'],
        ),
      ),
    );
    await pump(tester);

    // When
    await fillAndSubmit(tester);

    // Then
    expect(find.text('Invalid email or password.'), findsOneWidget);
  });

  // AF-01a — the address survives a rejection, the secret does not.
  testWidgets('GivenRejectedLogin_WhenRendered_ThenEmailKeptAndPasswordClear', (
    tester,
  ) async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<LoginOutcome>(
        Failure(kind: FailureKind.validation, errors: <String>['Rejected.']),
      ),
    );
    await pump(tester);

    // When
    await fillAndSubmit(tester);

    // Then
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.first.controller?.text, 'a@b.c');
    expect(fields.last.controller?.text, isEmpty);
  });

  // AF-01b — client-side validation.
  testWidgets('GivenEmptyPassword_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await fillAndSubmit(tester, password: '');

    // Then
    verifyNever(
      () => repository.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
      ),
    );
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  // AF-01b — a malformed address is refused before a request is made.
  testWidgets('GivenMalformedEmail_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await fillAndSubmit(tester, email: 'not-an-address');

    // Then
    verifyNever(
      () => repository.login(
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
      ),
    );
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  // AF-01d — API unreachable.
  testWidgets('GivenTransportFailure_WhenSubmitted_ThenRetryBannerIsShown', (
    tester,
  ) async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<LoginOutcome>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    await pump(tester);

    // When
    await fillAndSubmit(tester);

    // Then
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
  });

  // AF-01d — the retry sends the same submission again.
  testWidgets('GivenRetryBanner_WhenRetryTapped_ThenLoginIsAttemptedAgain', (
    tester,
  ) async {
    // Given
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer(
      (_) async => const FailureResult<LoginOutcome>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    await pump(tester);
    await fillAndSubmit(tester);

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).called(2);
  });

  // AF-01e — the Google control, offered only when the build configures it.
  testWidgets('GivenGoogleClientId_WhenRendered_ThenGoogleControlIsOffered', (
    tester,
  ) async {
    // Given / When
    await pump(tester, config: withGoogle);

    // Then
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  // AF-06e — a target that cannot run the flow shows no control, and the
  // credentials form stays the only route in.
  testWidgets('GivenUnsupportedTarget_WhenRendered_ThenGoogleControlIsHidden', (
    tester,
  ) async {
    // Given / When
    await pump(
      tester,
      config: withGoogle,
      google: GoogleSignInAvailability.unsupported,
    );

    // Then
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  // AF-06a — no client id, no control at all.
  testWidgets('GivenNoGoogleClientId_WhenRendered_ThenGoogleControlIsHidden', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(find.text('Continue with Google'), findsNothing);
  });

  // Issue #73: the privacy notice sits beside the Google control.
  testWidgets('GivenGoogleClientId_WhenRendered_ThenThePrivacyNoticeIsLinked', (
    tester,
  ) async {
    // Given / When
    await pump(tester, config: withGoogle);

    // Then
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Privacy notice'), findsOneWidget);
  });

  // UI-45 — the web build's visitors may have come for the plans; the
  // public home page has them, and the waiting list's form.
  testWidgets('GivenTheWebBuild_WhenPlansIsTapped_ThenTheHomePageLoads', (
    tester,
  ) async {
    // Given
    final opened = <(Uri, LaunchMode, String?)>[];
    await pump(
      tester,
      overrides: <Override>[
        publicHomeProvider.overrideWithValue(
          Uri.parse('https://heimdall.example/'),
        ),
        pageOpenerProvider.overrideWithValue((
          url, {
          mode = LaunchMode.platformDefault,
          webOnlyWindowName,
        }) async {
          opened.add((url, mode, webOnlyWindowName));

          return true;
        }),
      ],
    );

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Plans and waiting list'));
    await tester.pumpAndSettle();

    // Then — in place of the app, as a link would
    expect(opened, <(Uri, LaunchMode, String?)>[
      (
        Uri.parse('https://heimdall.example/'),
        LaunchMode.platformDefault,
        '_self',
      ),
    ]);
  });

  testWidgets('GivenAnInstalledApp_WhenRendered_ThenThereIsNoPlansLink', (
    tester,
  ) async {
    // When — no site beside it, and its people have an account
    await pump(
      tester,
      overrides: <Override>[publicHomeProvider.overrideWithValue(null)],
    );

    // Then
    expect(find.text('Plans and waiting list'), findsNothing);
  });

  testWidgets('GivenTheLoginScreen_WhenAboutIsTapped_ThenItOpensAbout', (
    tester,
  ) async {
    // Given
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const LoginScreen()),
        GoRoute(
          path: '/about',
          builder: (context, state) => const Text('about page'),
        ),
      ],
    );
    addTearDown(router.dispose);
    useWindow(tester, const Size(400, 900));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appConfigProvider.overrideWithValue(withoutGoogle),
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
          tokenStoreProvider.overrideWithValue(store),
          sessionExpiryTimerProvider.overrideWithValue(idleExpiryTimer),
          googleSignInGatewayProvider.overrideWithValue(
            _FakeGoogleSignInGateway(GoogleSignInAvailability.interactive),
          ),
        ],
        child: MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(TextButton, 'About'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('about page'), findsOneWidget);
  });

  // UI-43 — the sign-up page is offered only where an invitation can be
  // used.
  for (final mode in <RegistrationMode>[
    RegistrationMode.inviteOnly,
    RegistrationMode.openWithInvites,
  ]) {
    testWidgets(
      'GivenAScopeAcceptingInvitations_WhenRendered_ThenSignUpIsLinked '
      '${mode.name}',
      (tester) async {
        // Given
        when(() => repository.registrationMode(scopeId: 'scope-id'))
            .thenAnswer((_) async => Success<RegistrationMode>(mode));

        // When
        await pump(tester, scopeId: 'scope-id');

        // Then
        expect(
          find.widgetWithText(
            TextButton,
            'Have an invitation? Create an account',
          ),
          findsOneWidget,
        );
      },
    );
  }

  for (final mode in <RegistrationMode>[
    RegistrationMode.closed,
    RegistrationMode.openWithoutInvites,
  ]) {
    testWidgets(
      'GivenAScopeRefusingInvitations_WhenRendered_ThenSignUpIsNotLinked '
      '${mode.name}',
      (tester) async {
        // Given
        when(() => repository.registrationMode(scopeId: 'scope-id'))
            .thenAnswer((_) async => Success<RegistrationMode>(mode));

        // When
        await pump(tester, scopeId: 'scope-id');

        // Then
        expect(
          find.text('Have an invitation? Create an account'),
          findsNothing,
        );
      },
    );
  }

  testWidgets('GivenNoScope_WhenRendered_ThenNoModeIsAskedAndNoLinkShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    verifyNever(
      () => repository.registrationMode(scopeId: any(named: 'scopeId')),
    );
    expect(find.text('Have an invitation? Create an account'), findsNothing);
  });

  testWidgets('GivenAnUnreadableMode_WhenRendered_ThenSignUpIsNotLinked', (
    tester,
  ) async {
    // Given
    when(() => repository.registrationMode(scopeId: 'scope-id')).thenAnswer(
      (_) async => const FailureResult<RegistrationMode>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );

    // When
    await pump(tester, scopeId: 'scope-id');

    // Then
    expect(find.text('Have an invitation? Create an account'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('GivenTheSignUpLink_WhenTapped_ThenSignUpOpens', (tester) async {
    // Given
    when(() => repository.registrationMode(scopeId: 'scope-id')).thenAnswer(
      (_) async => const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const LoginScreen()),
        GoRoute(
          path: '/sign-up',
          builder: (context, state) => const Text('sign-up page'),
        ),
      ],
    );
    addTearDown(router.dispose);
    useWindow(tester, const Size(400, 900));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appConfigProvider.overrideWithValue(withoutGoogle),
          authRepositoryProvider.overrideWithValue(repository),
          scopeSourceProvider.overrideWithValue(
            const FixedScopeSource('scope-id'),
          ),
          tokenStoreProvider.overrideWithValue(store),
          sessionExpiryTimerProvider.overrideWithValue(idleExpiryTimer),
          googleSignInGatewayProvider.overrideWithValue(
            _FakeGoogleSignInGateway(GoogleSignInAvailability.interactive),
          ),
        ],
        child: MaterialApp.router(
          theme: buildLightTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(
      find.widgetWithText(TextButton, 'Have an invitation? Create an account'),
    );
    await tester.pumpAndSettle();

    // Then
    expect(find.text('sign-up page'), findsOneWidget);
  });

  // UI-43 step 5 — the sign-up ends here, and the screen says why.
  testWidgets('GivenAnAccountJustCreated_WhenRendered_ThenItIsReady', (
    tester,
  ) async {
    // Given
    await pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LoginScreen)),
    );

    // When
    container.read(sessionControllerProvider.notifier).noteAccountCreated();
    await tester.pumpAndSettle();

    // Then
    expect(
      find.text('Your account is ready. You can sign in now.'),
      findsOneWidget,
    );
  });

  testWidgets('GivenNoAccountJustCreated_WhenRendered_ThenNothingIsSaid', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(
      find.text('Your account is ready. You can sign in now.'),
      findsNothing,
    );
  });

  testWidgets('GivenCompactWidth_WhenRendered_ThenTheFormIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(400, 900));

    // Then
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('GivenMediumWidth_WhenRendered_ThenTheFormIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(800, 900));

    // Then
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('GivenExpandedWidth_WhenRendered_ThenTheFormIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester, size: const Size(1400, 900));

    // Then
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('GivenDarkTheme_WhenRendered_ThenTheFormIsShown', (tester) async {
    // Given / When
    await pump(tester, theme: buildDarkTheme(), config: withGoogle);

    // Then
    expect(find.text('Heimdall'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Enter in a field submits as well as the button, and the disabled button
  // does not cover that path.
  testWidgets('GivenASignInInFlight_WhenEnterIsPressedAgain_ThenOneIsSent', (
    tester,
  ) async {
    // Given
    final pending = Completer<Result<LoginOutcome>>();
    when(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer((_) => pending.future);
    await pump(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'a@b.c',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );

    // When
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    pending.complete(
      const FailureResult<LoginOutcome>(
        Failure(kind: FailureKind.validation, errors: <String>['Rejected.']),
      ),
    );
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.login(
        email: 'a@b.c',
        password: 'secret',
        scopeId: any(named: 'scopeId'),
      ),
    ).called(1);
  });
}
