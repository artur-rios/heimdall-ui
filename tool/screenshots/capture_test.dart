// Captures the application's main screens, in both themes and three window
// sizes, as PNG files:
//
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=before
//
// The files are written to `build/screenshots/<SHOTS>/` (see `capture`).
// `SHOTS=extra` draws instead the screens the ten-screen set leaves out (the
// other records, the scope's settings and owners, security, billing, the
// other listings, About in the shell, the fills on a card and the auth
// screens), at 360 and 1440, light, and dark for some of them. It
// lives outside `test/` on purpose: neither `tool/test_bundles.dart` nor the
// normal run picks it up, and it asserts nothing about the look.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/app_version.dart';
import 'package:heimdall_ui/app/router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/config/app_config.dart';
import 'package:heimdall_ui/core/files/file_saver.dart';
import 'package:heimdall_ui/core/network/dio_client.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/scope/scope_source.dart';
import 'package:heimdall_ui/core/secrets/screen_security.dart';
import 'package:heimdall_ui/core/secrets/secret_clipboard.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/about/domain/about_repository.dart';
import 'package:heimdall_ui/features/about/presentation/about_screen.dart';
import 'package:heimdall_ui/features/applications/domain/application.dart';
import 'package:heimdall_ui/features/applications/domain/application_credential.dart';
import 'package:heimdall_ui/features/applications/domain/application_credential_repository.dart';
import 'package:heimdall_ui/features/applications/domain/application_repository.dart';
import 'package:heimdall_ui/features/applications/presentation/application_detail_screen.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_entry.dart';
import 'package:heimdall_ui/features/audit_log/domain/audit_log_repository.dart';
import 'package:heimdall_ui/features/auth/domain/auth_repository.dart';
import 'package:heimdall_ui/features/auth/domain/google_sign_in_gateway.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/auth/domain/two_factor.dart';
import 'package:heimdall_ui/features/auth/presentation/session_controller.dart';
import 'package:heimdall_ui/features/auth/presentation/two_factor_screen.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_controller.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/billing_screen.dart';
import 'package:heimdall_ui/features/customer_accounts/presentation/customer_accounts_screen.dart';
import 'package:heimdall_ui/features/erasure_requests/domain/erasure_request_repository.dart';
import 'package:heimdall_ui/features/erasure_requests/domain/outstanding_erasure.dart';
import 'package:heimdall_ui/features/erasure_requests/presentation/erasure_request_list_screen.dart';
import 'package:heimdall_ui/features/google_users/domain/google_user.dart';
import 'package:heimdall_ui/features/google_users/domain/google_user_repository.dart';
import 'package:heimdall_ui/features/google_users/presentation/google_user_detail_screen.dart';
import 'package:heimdall_ui/features/permissions/domain/scope_permission.dart';
import 'package:heimdall_ui/features/permissions/domain/scope_permission_repository.dart';
import 'package:heimdall_ui/features/permissions/presentation/permission_detail_screen.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/persons/presentation/person_detail_screen.dart';
import 'package:heimdall_ui/features/persons/presentation/system_admin_list_screen.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart';
import 'package:heimdall_ui/features/plans/domain/plan_repository.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:heimdall_ui/features/profile/presentation/security_screen.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/invitations_screen.dart';
import 'package:heimdall_ui/features/scope_invitations/domain/scope_invitation.dart';
import 'package:heimdall_ui/features/scope_invitations/domain/scope_invitation_repository.dart';
import 'package:heimdall_ui/features/scopes/domain/pending_registration.dart';
import 'package:heimdall_ui/features/scopes/domain/pending_registration_repository.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/pending_registration_list_screen.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_owners_screen.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_sign_in_settings_screen.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_entry.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/waiting_list/presentation/waiting_list_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/support/dashboard_fakes.dart';
import '../../test/support/jwt.dart';
import '../../test/support/pump_app.dart';
import '../../test/support/secret_fakes.dart';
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
    this.route,
    this.home,
    this.afterRestore,
    this.role = 1,
    this.dark = false,
    this.scopeId,
  });

  final String name;
  final String location;
  final bool signedIn;

  /// The screen on a router of its own, at [location], as its widget tests
  /// draw it: the app's router would also build every page under it.
  final Widget Function(GoRouterState state)? route;

  /// The screen with no router at all.
  final Widget? home;

  /// What runs once the session is restored, before the first frame.
  final Future<void> Function(ProviderContainer container)? afterRestore;

  /// The signed-in role (1 is a System Admin).
  final int role;

  /// Whether the `extra` set draws it in the dark theme too.
  final bool dark;

  /// The scope the deployment serves; none is Heimdall's own.
  final String? scopeId;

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

class _MockApplicationRepository extends Mock
    implements ApplicationRepository {}

class _MockCredentialRepository extends Mock
    implements ApplicationCredentialRepository {}

class _MockScopePermissionRepository extends Mock
    implements ScopePermissionRepository {}

class _MockGoogleUserRepository extends Mock implements GoogleUserRepository {}

class _MockScopeInvitationRepository extends Mock
    implements ScopeInvitationRepository {}

class _MockPlanRepository extends Mock implements PlanRepository {}

class _MockErasureRequestRepository extends Mock
    implements ErasureRequestRepository {}

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

class _MockRegistrationInvitationRepository extends Mock
    implements RegistrationInvitationRepository {}

class _MockSystemSettingsRepository extends Mock
    implements SystemSettingsRepository {}

class _MockPendingRegistrationRepository extends Mock
    implements PendingRegistrationRepository {}

class _MockAboutRepository extends Mock implements AboutRepository {}

class _NoFileSaver implements FileSaver {
  @override
  Future<String?> saveText({
    required String fileName,
    required String contents,
    String mimeType = 'application/json',
  }) async => null;
}

const List<Size> _extraSizes = <Size>[Size(360, 760), Size(1440, 900)];

const String _scopeId = '00000000-0000-4000-8000-000000000001';

const Person _grace = Person(
  id: '00000000-0000-4000-8000-000000000102',
  name: 'Grace Hopper',
  email: 'grace@example.com',
  role: Role.scopeAdmin,
  scopeId: _scopeId,
);

const Person _alan = Person(
  id: '00000000-0000-4000-8000-000000000103',
  name: 'Alan Turing',
  email: 'alan@example.com',
  role: Role.user,
  scopeId: _scopeId,
);

void _stubPeople(_Fakes fakes) {
  when(
    () => fakes.persons.listScopeOwners(
      scopeId: any(named: 'scopeId'),
      name: any(named: 'name'),
      email: any(named: 'email'),
      includeDeleted: any(named: 'includeDeleted'),
      pageNumber: any(named: 'pageNumber'),
      pageSize: any(named: 'pageSize'),
    ),
  ).thenAnswer(
    (_) async => Success<envelope.Page<Person>>(_page(<Person>[_grace])),
  );
  when(
    () => fakes.persons.listScopePersons(
      scopeId: any(named: 'scopeId'),
      name: any(named: 'name'),
      email: any(named: 'email'),
      includeDeleted: any(named: 'includeDeleted'),
      pageNumber: any(named: 'pageNumber'),
      pageSize: any(named: 'pageSize'),
    ),
  ).thenAnswer(
    (_) async => Success<envelope.Page<Person>>(_page(<Person>[_alan])),
  );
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
          id: 'person-9',
          name: 'Hedy Lamarr',
          email: 'hedy@example.com',
        ),
      ]),
    ),
  );
}

List<Override> _registrationIs(_Fakes fakes, RegistrationMode mode) {
  when(() => fakes.auth.registrationMode(scopeId: any(named: 'scopeId')))
      .thenAnswer((_) async => Success<RegistrationMode>(mode));

  return fakes.overrides;
}

/// The screens the ten-screen set leaves out: `SHOTS=extra`.
final List<_Screen> _extraScreens = <_Screen>[
  _Screen(
    'person-detail',
    location: '/scopes/$_scopeId/persons/${_alan.id}',
    dark: true,
    route: (_) => PersonDetailScreen(scopeId: _scopeId, personId: _alan.id),
    prepare: (fakes) {
      when(
        () => fakes.persons.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer((_) async => const Success<Person>(_alan));
      when(
        () => fakes.accounts.deletionImpact(personId: any(named: 'personId')),
      ).thenAnswer(
        (_) async => const Success<DeletionImpact>(DeletionImpact()),
      );

      return fakes.overrides;
    },
  ),
  _Screen(
    'application-detail',
    location: '/scopes/$_scopeId/applications/app-1',
    route: (_) => const ApplicationDetailScreen(
      scopeId: _scopeId,
      applicationId: 'app-1',
    ),
    prepare: (fakes) {
      final applications = _MockApplicationRepository();
      final credentials = _MockCredentialRepository();
      when(
        () => applications.getById(
          scopeId: any(named: 'scopeId'),
          id: any(named: 'id'),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer(
        (_) async => Success<Application>(
          Application(
            id: 'app-1',
            name: 'Billing portal',
            ownerId: _grace.id,
            scopeId: _scopeId,
          ),
        ),
      );
      when(() => credentials.list(any(), any())).thenAnswer(
        (_) async => const Success<List<ApplicationCredential>>(
          <ApplicationCredential>[],
        ),
      );
      _stubPeople(fakes);

      return <Override>[
        ...fakes.overrides,
        applicationRepositoryProvider.overrideWithValue(applications),
        applicationCredentialRepositoryProvider.overrideWithValue(credentials),
      ];
    },
  ),
  _Screen(
    'permission-detail',
    location: '/scopes/$_scopeId/permissions/permission-1',
    route: (_) => const PermissionDetailScreen(
      scopeId: _scopeId,
      permissionId: 'permission-1',
    ),
    prepare: (fakes) {
      final permissions = _MockScopePermissionRepository();
      when(
        () => permissions.getById(
          scopeId: any(named: 'scopeId'),
          id: any(named: 'id'),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer(
        (_) async => const Success<ScopePermission>(
          ScopePermission(
            id: 'permission-1',
            name: 'read:invoices',
            description: 'May read the invoices of the account',
            scopeId: _scopeId,
          ),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        scopePermissionRepositoryProvider.overrideWithValue(permissions),
      ];
    },
  ),
  _Screen(
    'google-user-detail',
    location: '/scopes/$_scopeId/google-users/google-1',
    route: (_) => const GoogleUserDetailScreen(
      scopeId: _scopeId,
      googleUserId: 'google-1',
    ),
    prepare: (fakes) {
      final googleUsers = _MockGoogleUserRepository();
      when(
        () => googleUsers.getById(
          scopeId: any(named: 'scopeId'),
          id: any(named: 'id'),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer(
        (_) async => const Success<GoogleUser>(
          GoogleUser(
            id: 'google-1',
            name: 'Katherine Johnson',
            email: 'katherine@example.com',
            googleId: '1234567890',
            scopeId: _scopeId,
          ),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        googleUserRepositoryProvider.overrideWithValue(googleUsers),
      ];
    },
  ),
  _Screen(
    'scope-sign-in-settings',
    location: '/scopes/$_scopeId/sign-in-settings',
    route: (_) => const ScopeSignInSettingsScreen(scopeId: _scopeId),
    prepare: (fakes) {
      final googleUsers = _MockGoogleUserRepository();
      when(() => googleUsers.countIn(any()))
          .thenAnswer((_) async => const Success<int>(5));
      _stubDetail(fakes);

      return <Override>[
        ...fakes.overrides,
        googleUserRepositoryProvider.overrideWithValue(googleUsers),
      ];
    },
  ),
  _Screen(
    'scope-owners',
    location: '/scopes/$_scopeId/owners',
    route: (_) => const ScopeOwnersScreen(scopeId: _scopeId),
    prepare: (fakes) {
      final invitations = _MockScopeInvitationRepository();
      when(
        () => invitations.listForScope(
          any(),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async =>
            Success<envelope.Page<OwnerInvitation>>(_page(<OwnerInvitation>[])),
      );
      _stubPeople(fakes);
      _stubDetail(fakes);

      return <Override>[
        ...fakes.overrides,
        scopeInvitationRepositoryProvider.overrideWithValue(invitations),
      ];
    },
  ),
  _Screen(
    'security',
    location: '/profile/security',
    dark: true,
    role: 3,
    route: (_) => const SecurityScreen(),
    prepare: (fakes) {
      when(() => fakes.auth.twoFactorStatus()).thenAnswer(
        (_) async => const Success<TwoFactorStatus>(
          TwoFactorStatus(
            isActive: true,
            appEnabled: true,
            remainingRecoveryCodes: 8,
          ),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        secretClipboardProvider.overrideWithValue(RecordingSecretClipboard()),
        fileSaverProvider.overrideWithValue(_NoFileSaver()),
        screenSecurityProvider.overrideWithValue(RecordingScreenSecurity()),
      ];
    },
  ),
  _Screen(
    'billing',
    location: '/billing',
    role: 2,
    route: (_) => const BillingScreen(),
    prepare: (fakes) {
      final plans = _MockPlanRepository();
      when(plans.list).thenAnswer(
        (_) async => const Success<List<Plan>>(<Plan>[
          Plan(
            code: 'growth',
            name: 'Growth',
            maxScopes: 5,
            maxUsers: 10000,
            monthly: <Price>[Price(amount: 2900, currencyCode: 'USD')],
            yearly: <Price>[Price(amount: 29000, currencyCode: 'USD')],
          ),
        ]),
      );
      when(() => fakes.accounts.mine()).thenAnswer(
        (_) async => Success<CustomerAccount>(
          CustomerAccount(
            id: 'a1',
            status: CustomerAccountStatus.active,
            plan: 'growth',
            planName: 'Growth',
            maxScopes: 5,
            maxUsers: 10000,
            scopes: 2,
            users: 1400,
            complimentary: false,
            subscribed: true,
            billingCycle: 'monthly',
            currentPeriodEndsAt: DateTime.utc(2027, 1, 5, 12),
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        planRepositoryProvider.overrideWithValue(plans),
        billingIsWebProvider.overrideWithValue(true),
        billingLauncherProvider.overrideWithValue(
          (url, {required mode, webOnlyWindowName}) async => true,
        ),
      ];
    },
  ),
  _Screen(
    'home-invitation',
    dark: true,
    // A tonal answer, a badge and an icon tile on their cards.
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
      invitations: <ScopeInvitation>[
        ScopeInvitation(
          id: 'invitation-1',
          scopeId: _id(3),
          scopeName: 'Initech',
          invitedByName: 'Grace Hopper',
          expiresAt: DateTime.utc(2026, 12, 31, 12),
        ),
      ],
    ).overrides,
  ),
  _Screen(
    'home-account',
    role: 3,
    // A person with nothing to administer: the account's tiles, whose icon
    // boxes are fills on their cards.
    prepare: (fakes) => FakeDashboardRepositories(
      me: const Person(
        id: '00000000-0000-4000-8000-000000000101',
        name: 'Ada Lovelace',
        email: 'ada@example.com',
        role: Role.user,
      ),
    ).overrides,
  ),
  _Screen(
    'security-codes',
    location: '/profile/security',
    dark: true,
    role: 3,
    route: (_) => const SecurityScreen(),
    prepare: (fakes) {
      when(() => fakes.auth.twoFactorStatus()).thenAnswer(
        (_) async => const Success<TwoFactorStatus>(
          TwoFactorStatus(
            isActive: true,
            appEnabled: true,
            remainingRecoveryCodes: 8,
          ),
        ),
      );
      when(
        () => fakes.auth.regenerateRecoveryCodes(
          code: any(named: 'code'),
          recoveryCode: any(named: 'recoveryCode'),
        ),
      ).thenAnswer(
        (_) async => const Success<List<String>>(<String>[
          'K7QW-2MFD',
          'P9XA-4TRL',
          'B3NC-8VHE',
          'M5JY-6GSK',
          'R2DZ-9WQP',
          'H8LT-3CXN',
          'F4VB-7KMA',
          'Z6PE-1RJU',
        ]),
      );

      return <Override>[
        ...fakes.overrides,
        secretClipboardProvider.overrideWithValue(RecordingSecretClipboard()),
        fileSaverProvider.overrideWithValue(_NoFileSaver()),
        screenSecurityProvider.overrideWithValue(RecordingScreenSecurity()),
      ];
    },
    act: (tester) async {
      await _tapAfterScrolling(tester, find.text('Generate new codes'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Code from your second factor'),
        '123456',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Generate'));
      await tester.pumpAndSettle();
    },
  ),
  _Screen(
    'about',
    location: '/about',
    route: (_) => const AboutScreen(),
    prepare: (fakes) {
      final about = _MockAboutRepository();
      when(about.apiVersion)
          .thenAnswer((_) async => const Success<String>('9.0.0'));

      return <Override>[
        ...fakes.overrides,
        aboutRepositoryProvider.overrideWithValue(about),
      ];
    },
  ),
  _Screen(
    'erasure-requests',
    location: '/erasure-requests',
    route: (_) => const ErasureRequestListScreen(),
    prepare: (fakes) {
      final erasures = _MockErasureRequestRepository();
      when(
        () => erasures.list(
          overdueOnly: any(named: 'overdueOnly'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<OutstandingErasure>>(
          _page(<OutstandingErasure>[
            OutstandingErasure(
              subjectId: _id(201),
              isGoogleUser: false,
              requestedAt: DateTime.utc(2026, 11, 20),
              dueAt: DateTime.utc(2026, 12, 20),
              overdue: true,
              blockedReason: 'The subject is the last owner of a scope.',
            ),
            OutstandingErasure(
              subjectId: _id(202),
              isGoogleUser: true,
              requestedAt: DateTime.utc(2026, 12, 10),
              dueAt: DateTime.utc(2027, 1, 9),
              overdue: false,
            ),
          ]),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        erasureRequestRepositoryProvider.overrideWithValue(erasures),
      ];
    },
  ),
  _Screen(
    'customer-accounts',
    location: '/system-settings/customer-accounts',
    route: (_) => const CustomerAccountsScreen(),
    prepare: (fakes) {
      when(
        () => fakes.accounts.list(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          status: any(named: 'status'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<CustomerAccount>>(
          _page(<CustomerAccount>[
            CustomerAccount(
              id: 'a1',
              personId: _grace.id,
              name: _grace.name,
              email: _grace.email,
              status: CustomerAccountStatus.active,
              plan: 'growth',
              planName: 'Growth',
              maxScopes: 5,
              maxUsers: 10000,
              scopes: 2,
              users: 1200,
              complimentary: false,
              createdAt: DateTime.utc(2026, 12, 1),
            ),
            CustomerAccount(
              id: 'a2',
              status: CustomerAccountStatus.noPlan,
              scopes: 1,
              users: 40,
              complimentary: false,
              createdAt: DateTime.utc(2026, 11, 1),
            ),
          ]),
        ),
      );

      return fakes.overrides;
    },
  ),
  _Screen(
    'system-admins',
    location: '/system-admins',
    route: (_) => const SystemAdminListScreen(),
    prepare: (fakes) {
      when(
        () => fakes.persons.listSystemAdmins(
          name: any(named: 'name'),
          email: any(named: 'email'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<PersonSummary>>(
          _page(<PersonSummary>[
            PersonSummary(id: _ada.id, name: _ada.name, email: _ada.email),
            const PersonSummary(
              id: 'person-7',
              name: 'Margaret Hamilton',
              email: 'margaret@example.com',
            ),
          ]),
        ),
      );

      return fakes.overrides;
    },
  ),
  _Screen(
    'waiting-list',
    location: '/system-settings/waiting-list',
    route: (_) => const WaitingListScreen(),
    prepare: (fakes) {
      final waiting = _MockWaitingListRepository();
      when(
        () => waiting.list(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          confirmed: any(named: 'confirmed'),
          invited: any(named: 'invited'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<WaitingListEntry>>(
          _page(<WaitingListEntry>[
            WaitingListEntry(
              id: 'e1',
              email: 'ada@example.com',
              joinedAt: DateTime.utc(2026, 11, 1, 9),
              confirmedAt: DateTime.utc(2026, 11, 1, 9, 5),
            ),
            WaitingListEntry(
              id: 'e2',
              email: 'grace@example.com',
              joinedAt: DateTime.utc(2026, 11, 2, 9),
              confirmedAt: DateTime.utc(2026, 11, 2, 9, 5),
              invitedAt: DateTime.utc(2026, 12, 3, 10),
            ),
          ]),
        ),
      );

      return <Override>[
        ...fakes.overrides,
        waitingListRepositoryProvider.overrideWithValue(waiting),
      ];
    },
  ),
  _Screen(
    'invitations',
    location: '/scopes/$_scopeId/invitations',
    route: (_) => const InvitationsScreen(target: ScopeTarget(_scopeId)),
    prepare: (fakes) {
      final invitations = _MockRegistrationInvitationRepository();
      final settings = _MockSystemSettingsRepository();
      when(
        () => invitations.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<RegistrationInvitation>>(
          _page(<RegistrationInvitation>[
            RegistrationInvitation(
              id: 'i1',
              email: 'ada@example.com',
              status: InvitationStatus.pending,
              createdAt: DateTime.utc(2026, 12, 1, 9),
              expiresAt: DateTime.utc(2026, 12, 8, 9),
              invitedByName: 'Grace Hopper',
            ),
            RegistrationInvitation(
              id: 'i2',
              email: 'alan@example.com',
              status: InvitationStatus.used,
              createdAt: DateTime.utc(2026, 11, 1, 9),
              expiresAt: DateTime.utc(2026, 11, 8, 9),
              usedAt: DateTime.utc(2026, 11, 2, 9),
            ),
          ]),
        ),
      );
      when(settings.registrationMode).thenAnswer(
        (_) async =>
            const Success<RegistrationMode>(RegistrationMode.inviteOnly),
      );
      _stubDetail(fakes);

      return <Override>[
        ...fakes.overrides,
        registrationInvitationRepositoryProvider.overrideWithValue(invitations),
        systemSettingsRepositoryProvider.overrideWithValue(settings),
      ];
    },
  ),
  _Screen(
    'pending-registrations',
    location: '/scopes/$_scopeId/pending-registrations',
    route: (_) => const PendingRegistrationListScreen(scopeId: _scopeId),
    prepare: (fakes) {
      final pending = _MockPendingRegistrationRepository();
      when(
        () => pending.list(
          any(),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<PendingRegistration>>(
          _page(<PendingRegistration>[
            PendingRegistration(
              id: 'r1',
              name: 'Ada Lovelace',
              email: 'ada@example.com',
              createdAt: DateTime.utc(2026, 12, 20, 9),
              expiresAt: DateTime.utc(2026, 12, 21, 9),
              attemptsLeft: 7,
              expired: false,
            ),
            PendingRegistration(
              id: 'r2',
              name: 'Grace Hopper',
              email: 'grace@example.com',
              createdAt: DateTime.utc(2026, 12, 1, 9),
              expiresAt: DateTime.utc(2026, 12, 2, 9),
              attemptsLeft: 0,
              expired: true,
            ),
          ]),
        ),
      );
      _stubDetail(fakes);

      return <Override>[
        ...fakes.overrides,
        pendingRegistrationRepositoryProvider.overrideWithValue(pending),
      ];
    },
  ),
  _Screen(
    'sign-up',
    location: signUpRoute,
    signedIn: false,
    scopeId: _scopeId,
    prepare: (fakes) =>
        _registrationIs(fakes, RegistrationMode.openWithInvites),
  ),
  _Screen(
    'admin-sign-up',
    location: adminSignUpRoute,
    signedIn: false,
    prepare: (fakes) => _registrationIs(fakes, RegistrationMode.inviteOnly),
  ),
  _Screen(
    'customer-sign-up',
    location: customerSignUpRoute,
    signedIn: false,
    prepare: (fakes) => _registrationIs(fakes, RegistrationMode.inviteOnly),
  ),
  const _Screen(
    'password-recovery',
    location: '/password-recovery',
    signedIn: false,
  ),
  // No token in the link: "This link is incomplete".
  const _Screen('password-reset', location: '/password-reset', signedIn: false),
  const _Screen('verify-email', location: '/verify-email', signedIn: false),
  _Screen(
    'two-factor',
    signedIn: false,
    home: const TwoFactorScreen(),
    prepare: (fakes) {
      when(
        () => fakes.auth.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
          scopeId: any(named: 'scopeId'),
        ),
      ).thenAnswer(
        (_) async => const Success<LoginOutcome>(
          TwoFactorRequired(
            challengeToken: 'challenge',
            availableMethods: <String>['Totp'],
          ),
        ),
      );

      return fakes.overrides;
    },
    afterRestore: (container) => container
        .read(sessionControllerProvider.notifier)
        .signIn(email: _ada.email, password: 'secret'),
  ),
];

void main() {
  setUpAll(() async {
    registerFallbackValue(const AuditLogFilter());
    registerFallbackValue(const ScopeTarget(_scopeId));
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

  final extra = screenshotSet == 'extra';

  for (final screen in extra ? _extraScreens : _screens) {
    for (final (themeName, brightness) in _themes) {
      if (extra && brightness == Brightness.dark && !screen.dark) {
        continue;
      }

      for (final size in extra ? _extraSizes : _sizes) {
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
            scopeSourceProvider.overrideWithValue(
              FixedScopeSource(screen.scopeId),
            ),
            googleSignInGatewayProvider.overrideWithValue(
              _FakeGoogleSignInGateway(),
            ),
            ...(screen.prepare?.call(fakes) ?? fakes.overrides),
          ];

          final route = screen.route;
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
                      role: screen.role,
                      sub: _ada.id,
                      name: _ada.name,
                      email: _ada.email,
                    ),
                  )
                : null,
            overrides: overrides,
            builder: _appBuilder,
            afterRestore: screen.afterRestore,
            home: screen.home,
            routerFor: screen.home != null
                ? null
                : (container) {
                    if (route != null) {
                      return GoRouter(
                        initialLocation: screen.location,
                        routes: <RouteBase>[
                          GoRoute(
                            path: Uri.parse(screen.location).path,
                            builder: (context, state) => route(state),
                          ),
                        ],
                      );
                    }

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
