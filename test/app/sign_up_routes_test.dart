import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/heimdall_app.dart';
import 'package:heimdall_ui/app/router.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/entry/entry_link.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/presentation/admin_sign_up_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/customer_sign_up_screen.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/auth/presentation/sign_up_screen.dart';
import 'package:heimdall_ui/features/home/presentation/home_screen.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/dashboard_fakes.dart';
import '../support/jwt.dart';
import '../support/pump_app.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const String _scopeId = '6f1d3a00-0000-0000-0000-0000000000aa';
const String _code = 'ABCD-EFGH-JKMN-PQRS';

/// The three sign-up pages, by route, with the scope each checks a code
/// against — the calling application's for a scope's sign-up, none for
/// Heimdall's — and the kind of code it asks about, if it names one.
const List<(String, Type, String?, InvitationKind?)> _pages =
    <(String, Type, String?, InvitationKind?)>[
      (signUpRoute, SignUpScreen, _scopeId, null),
      (adminSignUpRoute, AdminSignUpScreen, null, null),
      (
        customerSignUpRoute,
        CustomerSignUpScreen,
        null,
        InvitationKind.customer,
      ),
    ];

/// UI-43, UI-44 through the application's own routes: the `code` each route
/// hands its page, from the address or from what start-up took out of it.
void main() {
  late InMemoryTokenStore store;
  late _MockAuthRepository repository;

  setUpAll(() {
    registerFallbackValue(InvitationKind.customer);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    store = InMemoryTokenStore();
    repository = _MockAuthRepository();
    rootBundle.clear();
    when(() => repository.registrationMode(scopeId: any(named: 'scopeId')))
        .thenAnswer(
          (_) async =>
              const Success<RegistrationMode>(RegistrationMode.inviteOnly),
        );
    when(
      () => repository.checkInvitationCode(
        code: any(named: 'code'),
        scopeId: any(named: 'scopeId'),
        kind: any(named: 'kind'),
      ),
    ).thenAnswer(
      (_) async =>
          const Success<InvitationCodeCheck>(InvitationCodeCheck(valid: true)),
    );
  });

  Future<ProviderContainer> pumpHeimdall(
    WidgetTester tester, {
    String? entryCode,
  }) async {
    useWindow(tester, compactWindow);
    final container = testContainer(
      store: store,
      overrides: <Override>[
        ...FakeDashboardRepositories().overrides,
        appConfigProvider.overrideWithValue(
          const AppConfig(apiBaseUrl: 'http://localhost:8080'),
        ),
        scopeSourceProvider.overrideWithValue(const FixedScopeSource(_scopeId)),
        authRepositoryProvider.overrideWithValue(repository),
        entryLinkProvider.overrideWith(
          () => EntryLinkController(EntryLink(invitationCode: entryCode)),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HeimdallApp(),
      ),
    );
    await tester.pumpAndSettle();

    return container;
  }

  String codeTyped(WidgetTester tester) => tester
      .widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Invitation code'),
          matching: find.byType(TextField),
        ),
      )
      .controller!
      .text;

  for (final (route, page, scopeId, kind) in _pages) {
    // Off the web nothing takes the code out of the address: the route hands
    // the page the one in its query.
    testWidgets(
      'GivenALinkWithACode_WhenOpened_ThenTheFormIsPrefilled $route',
      (tester) async {
        // Given
        final container = await pumpHeimdall(tester);

        // When
        container.read(routerProvider).go('$route?code=$_code');
        await tester.pumpAndSettle();

        // Then
        expect(find.byType(page), findsOneWidget);
        expect(codeTyped(tester), _code);
        verify(
          () => repository.checkInvitationCode(
            code: _code,
            scopeId: scopeId,
            kind: kind,
          ),
        ).called(1);
      },
    );

    // On the web start-up has taken the code out of the address already.
    testWidgets(
      'GivenAnEntryCode_WhenThePageOpens_ThenTheFormIsPrefilledOnce $route',
      (tester) async {
        // Given
        final container = await pumpHeimdall(tester, entryCode: _code);
        final router = container.read(routerProvider);

        // When
        router.go(route);
        await tester.pumpAndSettle();

        // Then
        expect(find.byType(page), findsOneWidget);
        expect(codeTyped(tester), _code);
        expect(container.read(entryLinkProvider).invitationCode, isNull);
        router.go('/login');
        await tester.pumpAndSettle();
        router.go(route);
        await tester.pumpAndSettle();
        expect(codeTyped(tester), isEmpty);
      },
    );

    // AF-43h — a session sent away from the page before it could take the
    // code must not leave the code for a visit after signing out.
    testWidgets(
      'GivenASessionAndAnEntryCode_WhenVisitedAfterSignOut_ThenEmpty $route',
      (tester) async {
        // Given
        await store.write(
          AuthToken(value: testJwt(), expiresAt: DateTime.utc(2030)),
        );
        final container = await pumpHeimdall(tester, entryCode: _code);
        final router = container.read(routerProvider);
        router.go(route);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        // When
        await container.read(sessionControllerProvider.notifier).signOut();
        await tester.pumpAndSettle();
        router.go(route);
        await tester.pumpAndSettle();

        // Then
        expect(find.byType(page), findsOneWidget);
        expect(codeTyped(tester), isEmpty);
      },
    );
  }
}
