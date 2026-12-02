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
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/presentation/login_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/auth/presentation/sign_up_screen.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/shared/forms/field_rules.dart';
import 'package:heimdall_ui/shared/widgets/failure_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// Google's half, faked: what it would have returned, without its SDK.
class _FakeGoogleSignInGateway implements GoogleSignInGateway {
  _FakeGoogleSignInGateway(this.availability);

  @override
  final GoogleSignInAvailability availability;

  final StreamController<GoogleIdTokenObtained> tokens =
      StreamController<GoogleIdTokenObtained>.broadcast();

  /// Closes the token stream the test feeds; registered as a tear-down.
  Future<void> close() => tokens.close();

  @override
  Future<void> initialize() async {}

  @override
  Stream<GoogleIdTokenObtained> get idTokens => tokens.stream;

  @override
  Future<GoogleSignInAttempt> obtainIdToken() async =>
      const GoogleIdTokenObtained('google-id-token');

  @override
  Future<void> signOut() async {}
}

const String _scopeId = '6f1d3a00-0000-0000-0000-0000000000aa';
const String _code = 'ABCD-EFGH-JKMN-PQRS';
const String _unavailable =
    "This scope isn't accepting sign-ups by invitation.";

const AppConfig _withoutGoogle = AppConfig(apiBaseUrl: 'http://localhost:8080');
const AppConfig _withGoogle = AppConfig(
  apiBaseUrl: 'http://localhost:8080',
  googleClientId: 'client-id.apps.googleusercontent.com',
);

void main() {
  late _MockAuthRepository repository;
  late GoRouter router;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String? scopeId = _scopeId,
    String? entryCode,
    Size size = compactWindow,
    ThemeData? theme,
    double? textScale,
    AppConfig config = _withoutGoogle,
    _FakeGoogleSignInGateway? google,
  }) {
    final gateway =
        google ??
        _FakeGoogleSignInGateway(GoogleSignInAvailability.interactive);
    addTearDown(gateway.close);

    return pumpApp(
      tester,
      size: size,
      theme: theme,
      textScale: textScale,
      overrides: <Override>[
        appConfigProvider.overrideWithValue(config),
        authRepositoryProvider.overrideWithValue(repository),
        scopeSourceProvider.overrideWithValue(FixedScopeSource(scopeId)),
        googleSignInGatewayProvider.overrideWithValue(gateway),
        entryLinkProvider.overrideWith(
          () => EntryLinkController(EntryLink(invitationCode: entryCode)),
        ),
      ],
      routerFor: (container) => router = GoRouter(
        initialLocation: '/sign-up',
        routes: <RouteBase>[
          GoRoute(
            path: '/sign-up',
            builder: (context, state) => SignUpScreen(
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
  }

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

  void answerRegisterWith(Result<void> result) {
    when(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) async => result);
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> fill(
    WidgetTester tester, {
    String name = 'Ada Lovelace',
    String email = 'ada@example.com',
    String password = 'long-enough',
    String? confirmation,
    String code = _code,
  }) async {
    await tester.enterText(field('Name'), name);
    await tester.enterText(field('Email'), email);
    await tester.enterText(field('Password'), password);
    await tester.enterText(field('Confirm password'), confirmation ?? password);
    await tester.enterText(field('Invitation code'), code);
    await tester.pumpAndSettle();
  }

  const invalidCode = 'This invitation code is not valid.';

  TextField codeTextField(WidgetTester tester) => tester.widget<TextField>(
    find.descendant(
      of: field('Invitation code'),
      matching: find.byType(TextField),
    ),
  );

  // Busy, the button shows a spinner instead of its label, so it is found by
  // its type: the form's only filled button.
  FilledButton createAccount(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
  }

  void verifyNoRegistration() => verifyNever(
    () => repository.register(
      name: any(named: 'name'),
      email: any(named: 'email'),
      password: any(named: 'password'),
      scopeId: any(named: 'scopeId'),
      invitationCode: any(named: 'invitationCode'),
    ),
  );

  setUp(() {
    repository = _MockAuthRepository();
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );
    answerCheckWith(const InvitationCodeCheck(valid: true));
  });

  testWidgets('GivenAnOpenScope_WhenOpened_ThenTheFormIsShown', (tester) async {
    // Given / When
    await pump(tester);

    // Then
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
    verify(() => repository.registrationMode(scopeId: _scopeId)).called(1);
  });

  // FR-RG-16, AF-43h — the link's code fills the field once and is checked
  // at once; the next visit without the link starts empty.
  testWidgets('GivenAnEntryCode_WhenOpened_ThenPrefilledAndChecked', (
    tester,
  ) async {
    // Given / When
    final container = await pump(tester, entryCode: _code);

    // Then
    expect(find.text(_code), findsOneWidget);
    expect(find.text('Valid invitation'), findsOneWidget);
    verify(() => repository.checkInvitationCode(code: _code, scopeId: _scopeId))
        .called(1);
    expect(container.read(entryLinkProvider).invitationCode, isNull);
  });

  testWidgets('GivenAnEntryCodeUsed_WhenOpenedAgain_ThenTheFieldIsEmpty', (
    tester,
  ) async {
    // Given
    await pump(tester, entryCode: _code);
    router.go('/login');
    await tester.pumpAndSettle();

    // When
    router.go('/sign-up');
    await tester.pumpAndSettle();

    // Then
    expect(find.text(_code), findsNothing);
    expect(find.text('Valid invitation'), findsNothing);
  });

  // AF-43b — the field says so, and the API still decides.
  testWidgets('GivenAnInvalidCode_WhenChecked_ThenTheFieldSaysSo', (
    tester,
  ) async {
    // Given
    answerCheckWith(const InvitationCodeCheck(valid: false));
    answerRegisterWith(const Success<void>(null));
    await pump(tester);

    // When
    await fill(tester);

    // Then
    expect(find.text('This invitation code is not valid.'), findsOneWidget);
    await submit(tester);
    verify(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: _code,
      ),
    ).called(1);
  });

  // FR-RG-12 — checked once it has 16 characters, spaces and hyphens aside.
  testWidgets('GivenAShortCode_WhenTyped_ThenItIsNotCheckedYet', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await tester.enterText(field('Invitation code'), 'ABCD-EFGH-JKMN-PQR');
    await tester.pumpAndSettle();

    // Then
    verifyNever(
      () => repository.checkInvitationCode(
        code: any(named: 'code'),
        scopeId: any(named: 'scopeId'),
      ),
    );
    expect(find.text('Valid invitation'), findsNothing);
  });

  testWidgets('GivenACompleteCode_WhenTyped_ThenItIsChecked', (tester) async {
    // Given
    await pump(tester);

    // When
    await tester.enterText(field('Invitation code'), 'ABCDEFGHJKMNPQRS');
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.checkInvitationCode(
        code: 'ABCDEFGHJKMNPQRS',
        scopeId: _scopeId,
      ),
    ).called(1);
    expect(find.text('Valid invitation'), findsOneWidget);
  });

  // Review focus 1 — the API ignores case, hyphens and spaces, so the UI
  // sends the code as typed, trimmed, and never refuses it for its format.
  testWidgets(
    'GivenALowerCaseSpacedCode_WhenChecked_ThenItIsSentTrimmedAsTyped',
    (tester) async {
      // Given
      answerRegisterWith(const Success<void>(null));
      await pump(tester);

      // When
      await fill(tester, code: '  abcd efgh-ijkl-mnop ');
      await submit(tester);

      // Then
      verify(
        () => repository.checkInvitationCode(
          code: 'abcd efgh-ijkl-mnop',
          scopeId: _scopeId,
        ),
      ).called(1);
      verify(
        () => repository.register(
          name: 'Ada Lovelace',
          email: 'ada@example.com',
          password: 'long-enough',
          scopeId: _scopeId,
          invitationCode: 'abcd efgh-ijkl-mnop',
        ),
      ).called(1);
    },
  );

  // A check answered after the code changed says nothing about the new one.
  testWidgets('GivenAChangedCode_WhenTheOldCheckAnswers_ThenItIsIgnored', (
    tester,
  ) async {
    // Given
    final pending = Completer<Result<InvitationCodeCheck>>();
    when(
      () => repository.checkInvitationCode(
        code: _code,
        scopeId: any(named: 'scopeId'),
      ),
    ).thenAnswer((_) => pending.future);
    await pump(tester);
    await tester.enterText(field('Invitation code'), _code);
    await tester.pump();

    // When
    await tester.enterText(field('Invitation code'), 'ABCD');
    pending.complete(
      const Success<InvitationCodeCheck>(InvitationCodeCheck(valid: true)),
    );
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Valid invitation'), findsNothing);
  });

  testWidgets('GivenAnEmptyForm_WhenSubmitted_ThenEveryFieldSaysWhy', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await submit(tester);

    // Then
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter a password.'), findsOneWidget);
    expect(find.text('Enter your invitation code.'), findsOneWidget);
    verifyNoRegistration();
  });

  testWidgets('GivenTheNameField_WhenRendered_ThenItHoldsTheNameLimit', (
    tester,
  ) async {
    // Given
    await pump(tester);

    // When
    await tester.enterText(field('Name'), 'a' * (nameMaxLength + 10));
    await tester.pump();

    // Then
    final text = tester.widget<TextField>(
      find.descendant(of: field('Name'), matching: find.byType(TextField)),
    );
    expect(text.maxLength, nameMaxLength);
    expect(text.controller!.text.length, nameMaxLength);
  });

  testWidgets('GivenABlankName_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await fill(tester, name: '   ');

    // When
    await submit(tester);

    // Then
    expect(find.text('Enter your name.'), findsOneWidget);
    verifyNoRegistration();
  });

  testWidgets('GivenAMalformedEmail_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await fill(tester, email: 'ada@');

    // When
    await submit(tester);

    // Then
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    verifyNoRegistration();
  });

  testWidgets('GivenAShortPassword_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await fill(tester, password: 'short');

    // When
    await submit(tester);

    // Then
    expect(
      find.text('Password must be at least $passwordMinLength characters.'),
      findsOneWidget,
    );
    verifyNoRegistration();
  });

  testWidgets('GivenMismatchedPasswords_WhenSubmitted_ThenNoRequestIsMade', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await fill(tester, confirmation: 'something-else');

    // When
    await submit(tester);

    // Then
    expect(find.text("Passwords don't match."), findsOneWidget);
    verifyNoRegistration();
  });

  // Review focus 2 — however often it is tapped, one registration is sent.
  testWidgets('GivenASubmitInFlight_WhenTappedAgain_ThenOneRequestIsSent', (
    tester,
  ) async {
    // Given
    final pending = Completer<Result<void>>();
    when(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) => pending.future);
    await pump(tester);
    await fill(tester);
    final button = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(button);

    // When
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    // Then
    verify(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).called(1);
    pending.complete(const Success<void>(null));
    await tester.pumpAndSettle();
  });

  // UI-43 step 5.
  testWidgets('GivenAnAcceptedSignUp_WhenSubmitted_ThenSignInSaysItIsReady', (
    tester,
  ) async {
    // Given
    answerRegisterWith(const Success<void>(null));
    await pump(tester);
    await fill(tester);

    // When
    await submit(tester);

    // Then
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('Your account is ready. You can sign in now.'),
      findsOneWidget,
    );
  });

  // AF-43c, AF-43d, AF-43e — the API's own words, as they came.
  for (final refusal in <Failure>[
    const Failure(
      kind: FailureKind.forbidden,
      errors: <String>['This scope accepts registrations by invitation only.'],
    ),
    const Failure(
      kind: FailureKind.validation,
      errors: <String>['This invitation code is not valid.'],
    ),
    const Failure(
      kind: FailureKind.conflict,
      errors: <String>['This address already has an account. Sign in instead.'],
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
        answerCheckWith(const InvitationCodeCheck(valid: true));
        answerRegisterWith(FailureResult<void>(refusal));
        await pump(tester);
        await fill(tester);

        // When
        await submit(tester);

        // Then
        expect(find.text(refusal.errors.single), findsWidgets);
        expect(find.byType(SignUpScreen), findsOneWidget);
        expect(find.text('Ada Lovelace'), findsOneWidget);
        if (refusal.kind == FailureKind.rateLimited) {
          expect(find.text('Try again in 30 seconds.'), findsOneWidget);
        }
      },
    );
  }

  // AF-43c — an error that names a field is shown against it as well.
  testWidgets('GivenAFieldError_WhenSubmitted_ThenTheFieldIsMarked', (
    tester,
  ) async {
    // Given
    answerRegisterWith(
      const FailureResult<void>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['Email is not valid.'],
        ),
      ),
    );
    await pump(tester);
    await fill(tester);

    // When
    await submit(tester);

    // Then
    final email = tester.widget<TextField>(
      find.descendant(of: field('Email'), matching: find.byType(TextField)),
    );
    expect(email.decoration?.errorText, 'Email is not valid.');
  });

  // A refusal of the submitted code says nothing of a code typed since: once
  // the new one checks valid, the field says so.
  testWidgets(
    'GivenARefusedCode_WhenAnotherValidCodeIsTyped_ThenTheFieldSaysValid',
    (tester) async {
      // Given
      answerRegisterWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['This invitation code is not valid.'],
          ),
        ),
      );
      await pump(tester);
      await fill(tester);
      await submit(tester);
      expect(codeTextField(tester).decoration?.errorText, invalidCode);

      // When
      await tester.enterText(field('Invitation code'), 'WXYZ-WXYZ-WXYZ-WXYZ');
      await tester.pumpAndSettle();

      // Then
      expect(codeTextField(tester).decoration?.errorText, isNull);
      expect(find.text('Valid invitation'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARefusedCode_WhenTheSameCodeIsTypedAgain_ThenTheRefusalStays',
    (tester) async {
      // Given
      answerRegisterWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['This invitation code is not valid.'],
          ),
        ),
      );
      await pump(tester);
      await fill(tester);
      await submit(tester);

      // When
      await tester.enterText(field('Invitation code'), ' $_code ');
      await tester.pumpAndSettle();

      // Then
      expect(codeTextField(tester).decoration?.errorText, invalidCode);
    },
  );

  // The banner follows the field: a refusal only of the code sent stops
  // showing once a different code is typed.
  testWidgets(
    'GivenARefusedCode_WhenAnotherValidCodeIsTyped_ThenTheBannerGoes',
    (tester) async {
      // Given
      answerRegisterWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['This invitation code is not valid.'],
          ),
        ),
      );
      await pump(tester);
      await fill(tester);
      await submit(tester);
      expect(find.byType(ErrorBanner), findsOneWidget);

      // When
      await tester.enterText(field('Invitation code'), 'WXYZ-WXYZ-WXYZ-WXYZ');
      await tester.pumpAndSettle();

      // Then
      expect(find.byType(ErrorBanner), findsNothing);
      expect(find.text('Valid invitation'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARefusedCode_WhenTheSameCodeIsTypedAgain_ThenTheBannerStays',
    (tester) async {
      // Given
      answerRegisterWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['This invitation code is not valid.'],
          ),
        ),
      );
      await pump(tester);
      await fill(tester);
      await submit(tester);

      // When
      await tester.enterText(field('Invitation code'), ' $_code ');
      await tester.pumpAndSettle();

      // Then
      expect(find.byType(ErrorBanner), findsOneWidget);
    },
  );

  // An error about another field is not answered by a new code.
  testWidgets(
    'GivenARefusalOfTheCodeAndTheEmail_WhenAnotherCodeIsTyped_ThenTheBannerStays',
    (tester) async {
      // Given
      answerRegisterWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>[
              'This invitation code is not valid.',
              'Email is not valid.',
            ],
          ),
        ),
      );
      await pump(tester);
      await fill(tester);
      await submit(tester);

      // When
      await tester.enterText(field('Invitation code'), 'WXYZ-WXYZ-WXYZ-WXYZ');
      await tester.pumpAndSettle();

      // Then
      expect(find.byType(ErrorBanner), findsOneWidget);
    },
  );

  // AF-43d — the address has an account: the way on is to sign in.
  testWidgets('GivenARegisteredAddress_WhenSigningIn_ThenSignInOpens', (
    tester,
  ) async {
    // Given
    answerRegisterWith(
      const FailureResult<void>(
        Failure(
          kind: FailureKind.conflict,
          errors: <String>[
            'This address already has an account. Sign in instead.',
          ],
        ),
      ),
    );
    await pump(tester);
    await fill(tester);
    await submit(tester);

    // When
    final back = find.widgetWithText(TextButton, 'Back to sign in');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();

    // Then
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  // AF-43f — nothing was refused, so the input stays and Retry resends it.
  testWidgets('GivenATransportFailure_WhenSubmitted_ThenRetryResends', (
    tester,
  ) async {
    // Given
    var calls = 0;
    when(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer(
      (_) async => calls++ == 0
          ? const FailureResult<void>(
              Failure(kind: FailureKind.network, errors: <String>[]),
            )
          : const Success<void>(null),
    );
    await pump(tester);
    await fill(tester);
    await submit(tester);
    expect(find.text(kUnreachableMessage), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    // Then
    expect(calls, 2);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  // AF-43a.
  testWidgets('GivenNoScope_WhenOpened_ThenThereIsNoForm', (tester) async {
    // Given / When
    await pump(tester, scopeId: null);

    // Then
    expect(find.text(_unavailable), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    verifyNever(
      () => repository.registrationMode(scopeId: any(named: 'scopeId')),
    );
  });

  for (final mode in <RegistrationMode>[
    RegistrationMode.closed,
    RegistrationMode.openWithoutInvites,
  ]) {
    testWidgets(
      'GivenAModeRefusingInvitations_WhenOpened_ThenThereIsNoForm ${mode.name}',
      (tester) async {
        // Given
        answerModeWith(Success<RegistrationMode>(mode));

        // When
        await pump(tester);

        // Then
        expect(find.text(_unavailable), findsOneWidget);
        expect(find.byType(TextFormField), findsNothing);
      },
    );
  }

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
      const Success<RegistrationMode>(RegistrationMode.openWithInvites),
    );

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();

    // Then
    expect(field('Invitation code'), findsOneWidget);
  });

  // AF-43g, FR-RG-15 — Google's ID token goes with the code typed here.
  testWidgets('GivenAGoogleToken_WhenItArrives_ThenTheTypedCodeGoesWithIt', (
    tester,
  ) async {
    // Given
    final gateway = _FakeGoogleSignInGateway(
      GoogleSignInAvailability.platformControl,
    );
    when(
      () => repository.signInWithGoogle(
        idToken: any(named: 'idToken'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer(
      (_) async => Success<AuthToken>(
        testToken(testJwt(role: 3, scopeId: _scopeId), viaGoogle: true),
      ),
    );
    await pump(tester, config: _withGoogle, google: gateway);
    await tester.enterText(field('Invitation code'), ' $_code ');
    await tester.pumpAndSettle();

    // When
    gateway.tokens.add(const GoogleIdTokenObtained('google-id-token'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: _scopeId,
        invitationCode: _code,
      ),
    ).called(1);
  });

  testWidgets('GivenAGoogleFlowRunHere_WhenActivated_ThenTheCodeGoesWithIt', (
    tester,
  ) async {
    // Given
    when(
      () => repository.signInWithGoogle(
        idToken: any(named: 'idToken'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer(
      (_) async => Success<AuthToken>(
        testToken(testJwt(role: 3, scopeId: _scopeId), viaGoogle: true),
      ),
    );
    await pump(tester, config: _withGoogle);
    await tester.enterText(field('Invitation code'), _code);
    await tester.pumpAndSettle();

    // When
    final google = find.text('Continue with Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.signInWithGoogle(
        idToken: 'google-id-token',
        scopeId: _scopeId,
        invitationCode: _code,
      ),
    ).called(1);
  });

  // The two ways in are one at a time: while Google's answer is being
  // exchanged, the form sends nothing, and it is offered again after.
  testWidgets('GivenAGoogleSignUpInFlight_WhenShown_ThenTheFormIsOff', (
    tester,
  ) async {
    // Given
    final pending = Completer<Result<AuthToken>>();
    when(
      () => repository.signInWithGoogle(
        idToken: any(named: 'idToken'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) => pending.future);
    answerRegisterWith(const Success<void>(null));
    await pump(tester, config: _withGoogle);
    await fill(tester);

    // When
    final google = find.text('Continue with Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pump();

    // Then
    expect(createAccount(tester).onPressed, isNull);
    expect(codeTextField(tester).enabled, isFalse);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    verifyNoRegistration();

    pending.complete(
      const FailureResult<AuthToken>(
        Failure(
          kind: FailureKind.forbidden,
          errors: <String>['Google sign-in is off for this scope.'],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(createAccount(tester).onPressed, isNotNull);
  });

  testWidgets('GivenASubmitInFlight_WhenShown_ThenGoogleIsOff', (tester) async {
    // Given
    final pending = Completer<Result<void>>();
    when(
      () => repository.register(
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
        scopeId: any(named: 'scopeId'),
        invitationCode: any(named: 'invitationCode'),
      ),
    ).thenAnswer((_) => pending.future);
    await pump(tester, config: _withGoogle);
    await fill(tester);

    // When
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    // Then
    final google = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Continue with Google'),
        matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
      ),
    );
    expect(google.onPressed, isNull);
    pending.complete(const Success<void>(null));
    await tester.pumpAndSettle();
  });

  testWidgets('GivenNoGoogleClientId_WhenOpened_ThenGoogleIsNotOffered', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(find.text('Continue with Google'), findsNothing);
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
      await pump(tester, size: size, config: _withGoogle);

      // Then
      expect(find.byType(TextFormField), findsNWidgets(5));
      expect(find.text('Continue with Google'), findsOneWidget);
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
    await pump(tester, textScale: 2, config: _withGoogle, entryCode: _code);

    // Then
    expect(find.byType(TextFormField), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenLargeText_WhenUnavailableCompact_ThenNothingOverflows', (
    tester,
  ) async {
    // Given / When
    await pump(tester, scopeId: null, textScale: 2);

    // Then
    expect(find.text(_unavailable), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
