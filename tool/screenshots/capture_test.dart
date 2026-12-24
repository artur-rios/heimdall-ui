// Captures the application's main screens, in both themes and three window
// sizes, as PNG files:
//
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=before
//
// The files are written to `build/screenshots/<SHOTS>/` (see `capture`). It
// lives outside `test/` on purpose: neither `tool/test_bundles.dart` nor the
// normal run picks it up, and it asserts nothing about the look.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/app/app_version.dart';
import 'package:heimdall_ui/app/router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_entry.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_log_repository.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/auth/domain/two_factor.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/support/dashboard_fakes.dart';
import '../../test/support/jwt.dart';
import '../../test/support/pump_app.dart';
import 'screenshot_support.dart';

/// What `lib/app/heimdall_app.dart`'s `builder:` does around every screen: the
/// screen in an `Expanded` with the bottom inset removed, and the version
/// footer under it. The session is never restoring here, so the restoring
/// screen is left out.
Widget _appBuilder(BuildContext context, Widget? child) => Column(
  children: <Widget>[
    Expanded(
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: child ?? const SizedBox(),
      ),
    ),
    const AppVersionFooter(),
  ],
);

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockPersonRepository extends Mock implements PersonRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuditLogRepository extends Mock implements AuditLogRepository {}

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

/// Google's half, faked: nothing here reaches Google's SDK or the network.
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
      const GoogleSignInCancelled();

  @override
  Future<void> signOut() async {}
}

String _id(int n) => '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}';

const List<(String, String)> _scopeNames = <(String, String)>[
  ('Acme', 'The first tenant'),
  ('Globex', 'Logistics and freight'),
  ('Initech', 'Internal tools for the payroll team'),
  ('Umbrella', 'Research partners'),
  ('Hooli', 'Consumer apps'),
  ('Stark Industries', 'Hardware and prototyping'),
  ('Wayne Enterprises', 'Security products'),
  ('Wonka', 'Storefront and loyalty'),
  ('Soylent', 'Supply chain'),
  ('Cyberdyne', 'Machine learning platform'),
];

final List<Scope> _scopes = <Scope>[
  for (var i = 0; i < _scopeNames.length; i++)
    Scope(
      id: _id(i + 1),
      name: _scopeNames[i].$1,
      description: _scopeNames[i].$2,
      googleSignInEnabled: i.isEven,
      registrationMode: i % 3 == 0
          ? RegistrationMode.inviteOnly
          : RegistrationMode.closed,
      ownerIds: <String>[_id(101), if (i.isOdd) _id(102)],
      isDeleted: i == 8,
      createdAt: DateTime.utc(2026, 3, 1 + i, 9),
      updatedAt: DateTime.utc(2026, 11, 2 + i, 14, 30),
    ),
];

envelope.Page<T> _page<T>(List<T> items) => envelope.Page<T>(
  items: items,
  pageNumber: 1,
  pageSize: 20,
  totalItems: items.length,
  totalPages: 1,
);

final List<AuditEntry> _auditEntries = <AuditEntry>[
  for (var i = 0; i < 10; i++)
    AuditEntry(
      id: 'audit-$i',
      recordedAt: DateTime.utc(2026, 12, 20 - i, 8 + i, 15),
      actorId: _id(101),
      actorRole: i % 4 == 3 ? Role.scopeAdmin : Role.systemAdmin,
      action: const <String>[
        'CreateScopeCommand',
        'UpdateScopeCommand',
        'DeletePersonCommand',
        'CreateApplicationCommand',
        'UpdatePersonCommand',
      ][i % 5],
      targetId: _id(i + 1),
      succeeded: i % 4 != 3,
      failureReason: i % 4 == 3
          ? 'You are not an owner of the target scope.'
          : null,
    ),
];

const Person _ada = Person(
  id: '00000000-0000-4000-8000-000000000101',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  role: Role.systemAdmin,
);

const List<Size> _sizes = <Size>[
  Size(360, 760),
  Size(768, 1024),
  Size(1440, 900),
];

const List<(String, Brightness)> _themes = <(String, Brightness)>[
  ('light', Brightness.light),
  ('dark', Brightness.dark),
];

/// What a screen needs to be reached and drawn.
class _Screen {
  const _Screen(
    this.name, {
    this.location = '/',
    this.signedIn = true,
    this.prepare,
    this.act,
  });

  final String name;
  final String location;
  final bool signedIn;

  /// Stubs the repositories the screen reads, and returns what to override.
  final List<Override> Function(_Fakes fakes)? prepare;

  /// What the person does before the shot, after the screen is drawn.
  final Future<void> Function(WidgetTester tester)? act;
}

class _Fakes {
  final _MockScopeRepository scopes = _MockScopeRepository();
  final _MockPersonRepository persons = _MockPersonRepository();
  final _MockAuthRepository auth = _MockAuthRepository();
  final _MockAuditLogRepository audit = _MockAuditLogRepository();
  final _MockCustomerAccountRepository accounts =
      _MockCustomerAccountRepository();

  void scopeList(Result<envelope.Page<Scope>> result) {
    when(
      () => scopes.list(
        name: any(named: 'name'),
        includeDeleted: any(named: 'includeDeleted'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer((_) async => result);
  }

  List<Override> get overrides => <Override>[
    scopeRepositoryProvider.overrideWithValue(scopes),
    personRepositoryProvider.overrideWithValue(persons),
    authRepositoryProvider.overrideWithValue(auth),
    auditLogRepositoryProvider.overrideWithValue(audit),
    customerAccountRepositoryProvider.overrideWithValue(accounts),
  ];
}

Future<void> _tapAfterScrolling(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final List<_Screen> _screens = <_Screen>[
  const _Screen('sign-in', location: '/login', signedIn: false),
  _Screen(
    'home',
    prepare: (fakes) => FakeDashboardRepositories(
      scopes: _scopes.where((s) => !s.isDeleted).toList(),
      activeTotal: 9,
      deletedScopes: 1,
      persons: 12,
      applications: 7,
      permissions: 21,
      googleUsers: 5,
      systemAdmins: 3,
      me: _ada,
    ).overrides,
  ),
  _Screen(
    'scopes',
    location: '/scopes',
    prepare: (fakes) {
      fakes.scopeList(Success<envelope.Page<Scope>>(_page(_scopes)));

      return fakes.overrides;
    },
  ),
  _Screen(
    'scope-detail',
    location: '/scopes/${_id(1)}',
    prepare: (fakes) {
      _stubDetail(fakes);

      return fakes.overrides;
    },
  ),
  _Screen(
    'scope-create',
    location: '/scopes/new',
    prepare: (fakes) {
      when(
        () => fakes.persons.listScopeAdmins(
          name: any(named: 'name'),
          email: any(named: 'email'),
          excludeOwnersOfScopeId: any(named: 'excludeOwnersOfScopeId'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<PersonSummary>>(
          _page(<PersonSummary>[
            const PersonSummary(
              id: 'person-1',
              name: 'Grace Hopper',
              email: 'grace@example.com',
            ),
            const PersonSummary(
              id: 'person-2',
              name: 'Alan Turing',
              email: 'alan@example.com',
            ),
          ]),
        ),
      );

      return fakes.overrides;
    },
    act: (tester) async {
      // An owner is chosen, the name is left empty: the name is the one field
      // in error.
      await tester.tap(find.text('Add owner'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grace Hopper'));
      await tester.pumpAndSettle();
      await _tapAfterScrolling(tester, find.text('Create scope'));
    },
  ),
  _Screen(
    'confirm',
    // The scopes list has no delete control: the confirmation is the scope
    // record's, opened over it.
    location: '/scopes/${_id(1)}',
    prepare: (fakes) {
      _stubDetail(fakes);

      return fakes.overrides;
    },
    act: (tester) => _tapAfterScrolling(tester, find.text('Delete scope')),
  ),
  _Screen(
    'profile',
    location: '/profile',
    prepare: (fakes) {
      when(
        () => fakes.persons.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer((_) async => const Success<Person>(_ada));
      when(() => fakes.auth.twoFactorStatus()).thenAnswer(
        (_) async => const Success<TwoFactorStatus>(
          TwoFactorStatus(
            isActive: true,
            appEnabled: true,
            remainingRecoveryCodes: 8,
          ),
        ),
      );

      return fakes.overrides;
    },
  ),
  _Screen(
    'audit-log',
    location: '/audit-log',
    prepare: (fakes) {
      when(
        () => fakes.audit.list(
          filter: any(named: 'filter'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<AuditEntry>>(_page(_auditEntries)),
      );

      return fakes.overrides;
    },
  ),
  _Screen(
    'empty',
    location: '/scopes',
    prepare: (fakes) {
      fakes.scopeList(Success<envelope.Page<Scope>>(_page(<Scope>[])));

      return fakes.overrides;
    },
  ),
  _Screen(
    'error',
    location: '/scopes',
    prepare: (fakes) {
      fakes.scopeList(
        const FailureResult<envelope.Page<Scope>>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
      );

      return fakes.overrides;
    },
  ),
];

void _stubDetail(_Fakes fakes) {
  when(
    () => fakes.scopes.getById(
      any(),
      includeDeleted: any(named: 'includeDeleted'),
    ),
  ).thenAnswer((_) async => Success<Scope>(_scopes.first));
  when(
    () => fakes.accounts.list(
      page: any(named: 'page'),
      pageSize: any(named: 'pageSize'),
      status: any(named: 'status'),
    ),
  ).thenAnswer(
    (_) async =>
        Success<envelope.Page<CustomerAccount>>(_page(<CustomerAccount>[])),
  );
}

void main() {
  setUpAll(() async {
    registerFallbackValue(const AuditLogFilter());
    await loadScreenshotFonts();
    // The real application hides the debug ribbon.
    WidgetsApp.debugAllowBannerOverride = false;
  });

  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // No focus ring is drawn on a control nobody has focused with a keyboard.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
  });

  for (final screen in _screens) {
    for (final (themeName, brightness) in _themes) {
      for (final size in _sizes) {
        testWidgets('${screen.name}_${themeName}_${size.width.round()}', (
          tester,
        ) async {
          // flutter_test paints every elevation shadow as a solid black
          // outline; the application draws a soft one. Put back before the
          // framework checks its debug variables.
          debugDisableShadows = false;
          addTearDown(() => debugDisableShadows = true);

          final fakes = _Fakes();
          final overrides = <Override>[
            appConfigProvider.overrideWithValue(
              const AppConfig(apiBaseUrl: 'http://localhost:8080'),
            ),
            scopeSourceProvider.overrideWithValue(const FixedScopeSource(null)),
            googleSignInGatewayProvider.overrideWithValue(
              _FakeGoogleSignInGateway(),
            ),
            ...(screen.prepare?.call(fakes) ?? fakes.overrides),
          ];

          await pumpApp(
            tester,
            size: size,
            theme: brightness == Brightness.dark
                ? buildDarkTheme()
                : buildLightTheme(),
            store: InMemoryTokenStore(),
            token: screen.signedIn
                ? testToken(
                    testJwt(
                      role: 1,
                      sub: _ada.id,
                      name: _ada.name,
                      email: _ada.email,
                    ),
                  )
                : null,
            overrides: overrides,
            builder: _appBuilder,
            routerFor: (container) {
              final router = container.read(routerProvider);
              if (screen.location != '/') {
                router.go(screen.location);
              }

              return router;
            },
          );

          if (screen.act != null) {
            await screen.act!(tester);
          }

          // Whatever the router focused first is not what a person sees.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          await capture(tester, screen.name);
        });
      }
    }
  }
}
