import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/entry/entry_link.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/presentation/customer_sign_up_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/login_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/shared/widgets/page_title.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const String _code = 'ABCD-EFGH-JKMN-PQRS';
const String _title = 'Create your customer account';
const String _closed = 'Sign-up is closed.';

void main() {
  late _MockAuthRepository repository;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String? entryCode,
    Size size = compactWindow,
    double? textScale,
  }) => pumpApp(
    tester,
    size: size,
    textScale: textScale,
    overrides: <Override>[
      appConfigProvider.overrideWithValue(
        const AppConfig(apiBaseUrl: 'http://localhost:8080'),
      ),
      authRepositoryProvider.overrideWithValue(repository),
      scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
      entryLinkProvider.overrideWith(
        () => EntryLinkController(EntryLink(invitationCode: entryCode)),
      ),
    ],
    routerFor: (container) => GoRouter(
      initialLocation: '/customer-sign-up',
      routes: <RouteBase>[
        GoRoute(
          path: '/customer-sign-up',
          builder: (context, state) => CustomerSignUpScreen(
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
        kind: any(named: 'kind'),
      ),
    ).thenAnswer((_) async => Success<InvitationCodeCheck>(check));
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  setUpAll(() {
    registerFallbackValue(InvitationKind.customer);
  });

  setUp(() {
    repository = _MockAuthRepository();
    answerModeWith(
      const Success<RegistrationMode>(RegistrationMode.inviteOnly),
    );
    answerCheckWith(const InvitationCodeCheck(valid: true));
  });

  testWidgets('GivenHeimdallInviteOnly_WhenOpened_ThenTheFormIsShown', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(find.text(_title), findsOneWidget);
    expect(PageTitle.currentLabel, contains(_title));
    expect(field('Invitation code'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    verify(() => repository.registrationMode()).called(1);
  });

  // AF-74 — Heimdall's mode decides, as for an administrator.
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
  });

  // Only a customer code is valid here: the check names the kind.
  testWidgets('GivenAnEntryCode_WhenOpened_ThenCheckedAsACustomerCode', (
    tester,
  ) async {
    // Given / When
    await pump(tester, entryCode: _code);

    // Then
    expect(find.text('Valid invitation'), findsOneWidget);
    verify(
      () => repository.checkInvitationCode(
        code: _code,
        kind: InvitationKind.customer,
      ),
    ).called(1);
  });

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

  testWidgets(
    'GivenAValidCode_WhenSubmitted_ThenRegisterCustomerIsCalledAndSignInFollows',
    (tester) async {
      // Given
      when(
        () => repository.registerCustomer(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          invitationCode: any(named: 'invitationCode'),
        ),
      ).thenAnswer((_) async => const Success<void>(null));
      await pump(tester);
      await tester.enterText(field('Name'), 'Ada Lovelace');
      await tester.enterText(field('Email'), 'ada@example.com');
      await tester.enterText(field('Password'), 'long-enough');
      await tester.enterText(field('Confirm password'), 'long-enough');
      await tester.enterText(field('Invitation code'), _code);
      await tester.pumpAndSettle();

      // When
      final button = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      // Then
      verify(
        () => repository.registerCustomer(
          name: 'Ada Lovelace',
          email: 'ada@example.com',
          password: 'long-enough',
          invitationCode: _code,
        ),
      ).called(1);
      verifyNever(
        () => repository.registerAdmin(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          invitationCode: any(named: 'invitationCode'),
        ),
      );
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Your account is ready. You can sign in now.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenLargeText_WhenOpenedCompact_ThenNothingOverflows', (
    tester,
  ) async {
    // Given / When
    await pump(tester, textScale: 2);

    // Then
    expect(find.text(_title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
