import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_detail_controller.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_detail_screen.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:heimdall_ui/shared/forms/unsaved_changes.dart';
import 'package:heimdall_ui/shared/layout/app_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

const _acme = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  googleSignInEnabled: true,
  registrationMode: RegistrationMode.inviteOnly,
  ownerIds: <String>['person-1'],
);

/// Billed to a frozen account, its holder gone; Grace still owns it.
const _frozen = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  ownerIds: <String>['person-1', 'person-2'],
  customerAccountId: 'account-old',
  customerAccountFrozen: true,
);

const Scope _billed = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: '',
  customerAccountId: 'account-1',
);

CustomerAccount _account(String id, {String? personId, String? name}) =>
    CustomerAccount(
      id: id,
      personId: personId,
      name: name,
      email: name == null
          ? null
          : '${name.split(' ').first.toLowerCase()}@x.io',
      status: CustomerAccountStatus.active,
      planName: 'Growth',
      scopes: 1,
      users: 10,
      complimentary: false,
      createdAt: DateTime.utc(2026, 12, 1),
    );

/// Billed to an account that is suspended for unpaid invoices.
const _suspended = Scope(
  id: 'scope-1',
  name: 'Acme',
  description: 'The first tenant',
  ownerIds: <String>['person-1'],
  customerAccountId: 'account-1',
  customerAccountSuspended: true,
);

const _suspendedNotice =
    "This scope's account is suspended. Its apps can't sign anyone in, and "
    'nothing in it can be created or changed.';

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
  late _MockCustomerAccountRepository accounts;
  late InMemoryTokenStore store;
  late ProviderContainer container;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = _expanded,
    ThemeData? theme,
    int role = 1,
    String sub = 'person-1',
    String? ownedScopeIds,
    bool customer = false,
  }) async {
    router = GoRouter(
      initialLocation: '/scopes/scope-1',
      // Nested and guarded as the app's own router is (#156).
      routes: <RouteBase>[
        GoRoute(
          path: '/scopes',
          builder: (context, state) => const Scaffold(body: Text('listing')),
          routes: <RouteBase>[
            GoRoute(
              path: ':scopeId',
              builder: (context, state) =>
                  ScopeDetailScreen(scopeId: state.pathParameters['scopeId']!),
              onExit: confirmLeaveWithUnsavedChanges,
              routes: <RouteBase>[
                GoRoute(
                  path: 'sign-in-settings',
                  builder: (context, state) =>
                      const Scaffold(body: Text('sign-in settings')),
                ),
                GoRoute(
                  path: 'pending-registrations',
                  builder: (context, state) =>
                      const Scaffold(body: Text('pending')),
                ),
                GoRoute(
                  path: 'invitations',
                  builder: (context, state) =>
                      const Scaffold(body: Text('invitations')),
                ),
                GoRoute(
                  path: 'persons',
                  builder: (context, state) =>
                      const Scaffold(body: Text('persons')),
                ),
                // In the shell, so it can be signed out from.
                GoRoute(
                  path: 'owners',
                  builder: (context, state) => const AppShell(
                    currentRoute: '/scopes',
                    title: Text('owners'),
                    body: SizedBox(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );

    container = await pumpApp(
      tester,
      router: router,
      size: size,
      theme: theme,
      store: store,
      token: testToken(
        testJwt(
          role: role,
          sub: sub,
          ownedScopeIds: ownedScopeIds,
          extra: <String, Object?>{if (customer) 'customerAccount': true},
        ),
      ),
      overrides: <Override>[
        scopeRepositoryProvider.overrideWithValue(repository),
        customerAccountRepositoryProvider.overrideWithValue(accounts),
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

  /// The deletion controls sit at the bottom of a scrolling detail, so they
  /// are not on screen until the view is brought to them.
  Future<void> tapAfterScrolling(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  void answerDeleteWith(Result<void> result) {
    when(() => repository.delete(any())).thenAnswer((_) async => result);
  }

  void answerHardDeleteWith(Result<void> result) {
    when(() => repository.hardDelete(any())).thenAnswer((_) async => result);
  }

  void answerUpdateWith(Result<Scope> result) {
    when(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockScopeRepository();
    accounts = _MockCustomerAccountRepository();
    store = InMemoryTokenStore();
  });

  testWidgets('GivenAScope_WhenOpened_ThenTheRecordIsShown', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(TextFormField, 'Acme'), findsOneWidget);
  });

  testWidgets('GivenAScope_WhenOpened_ThenItsIdIsShown', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.text('Scope ID'), findsOneWidget);
    expect(find.widgetWithText(SelectableText, 'scope-1'), findsOneWidget);
  });

  testWidgets('GivenAScope_WhenCopyIdTapped_ThenTheIdIsOnTheClipboard', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }

        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester);

    // When
    await tester.tap(find.byTooltip('Copy scope ID'));
    await tester.pump();

    // Then
    expect(copied, 'scope-1');
    expect(find.text('Scope ID copied.'), findsOneWidget);
  });

  testWidgets('GivenAScope_WhenOpened_ThenItsContentsAreLinked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(ListTile, 'Persons'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Applications'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Permissions'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Google users'), findsOneWidget);
  });

  testWidgets(
    'GivenASystemAdmin_WhenTheScopeOpens_ThenPendingRegistrationsIsLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester);

      // Then
      expect(
        find.widgetWithText(ListTile, 'Pending registrations'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenAScopeAdminOwningTheScope_WhenTheScopeOpens_ThenPendingRegistrationsIsLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-1');

      // Then
      expect(
        find.widgetWithText(ListTile, 'Pending registrations'),
        findsOneWidget,
      );
    },
  );

  // A customer's new scope isn't in the token they signed in with; the scope's
  // own owners, which the API reads, say they own it.
  testWidgets(
    'GivenAnOwnerWhoseTokenPredatesTheScope_WhenTheScopeOpens_ThenPendingRegistrationsAndInvitationsAreLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-2');

      // Then
      expect(
        find.widgetWithText(ListTile, 'Pending registrations'),
        findsOneWidget,
      );
      expect(find.widgetWithText(ListTile, 'Invitations'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAScopeAdminNotOwningTheScope_WhenTheScopeOpens_ThenPendingRegistrationsIsNotLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester, role: 2, sub: 'person-9', ownedScopeIds: 'scope-2');

      // Then
      expect(
        find.widgetWithText(ListTile, 'Pending registrations'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'GivenADeletedScope_WhenOpened_ThenPendingRegistrationsIsNotLinked',
    (tester) async {
      // Given — the API answers 404 for a deleted scope's registrations.
      answerGetWith(const Success<Scope>(_deleted));

      // When
      await pump(tester);

      // Then
      expect(
        find.widgetWithText(ListTile, 'Pending registrations'),
        findsNothing,
      );
      expect(find.widgetWithText(ListTile, 'Persons'), findsOneWidget);
    },
  );

  testWidgets('GivenAScope_WhenPendingRegistrationsIsTapped_ThenItOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    // The shell's toolbar is taller, so the tile can sit below the window.
    final pending = find.widgetWithText(ListTile, 'Pending registrations');
    await tester.ensureVisible(pending);
    await tester.tap(pending);
    await tester.pumpAndSettle();

    // Then
    expect(find.text('pending'), findsOneWidget);
  });

  testWidgets(
    'GivenASystemAdmin_WhenTheScopeOpens_ThenInvitationsIsLinkedWithTheMode',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester);

      // Then — right after Pending registrations, its subtitle the mode.
      final invitations = find.widgetWithText(ListTile, 'Invitations');
      expect(invitations, findsOneWidget);
      expect(
        find.descendant(of: invitations, matching: find.text('Invite only')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: invitations,
          matching: find.byIcon(Icons.mail_outline),
        ),
        findsOneWidget,
      );
      final titles = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((tile) => tile.title is Text ? (tile.title! as Text).data : null)
          .toList();
      expect(
        titles.indexOf('Invitations'),
        titles.indexOf('Pending registrations') + 1,
      );
    },
  );

  testWidgets(
    'GivenAScopeAdminOwningTheScope_WhenTheScopeOpens_ThenInvitationsIsLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-1');

      // Then
      expect(find.widgetWithText(ListTile, 'Invitations'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAScopeAdminNotOwningTheScope_WhenTheScopeOpens_ThenInvitationsIsNotLinked',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_acme));

      // When
      await pump(tester, role: 2, sub: 'person-9', ownedScopeIds: 'scope-2');

      // Then
      expect(find.widgetWithText(ListTile, 'Invitations'), findsNothing);
    },
  );

  testWidgets('GivenADeletedScope_WhenOpened_ThenInvitationsIsNotLinked', (
    tester,
  ) async {
    // Given — a deleted scope is read-only.
    answerGetWith(const Success<Scope>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(ListTile, 'Invitations'), findsNothing);
  });

  testWidgets('GivenAScope_WhenInvitationsIsTapped_ThenItOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Invitations'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Invitations'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('invitations'), findsOneWidget);
  });

  testWidgets('GivenAScope_WhenOpened_ThenItsWaysInAreSummarised', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.text('Sign-in & sign-up'), findsOneWidget);
    expect(
      find.text('Google on · Invite only · Default email links'),
      findsOneWidget,
    );
  });

  testWidgets('GivenTheSignInLink_WhenTapped_ThenTheSettingsOpen', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tester.tap(find.text('Sign-in & sign-up'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('sign-in settings'), findsOneWidget);
  });

  testWidgets('GivenAScope_WhenOpened_ThenNoGoogleSwitchIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(SwitchListTile, 'Google Sign-In'), findsNothing);
  });

  testWidgets('GivenALinkedSection_WhenTapped_ThenItOpens', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(ListTile, 'Persons'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('persons'), findsOneWidget);
  });

  testWidgets('GivenAnEdit_WhenSaved_ThenTheNewValuesAreSent', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme Ltd', description: 'The first tenant'),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.update(
        id: 'scope-1',
        name: 'Acme Ltd',
        description: 'The first tenant',
        defaultLegalBasis: null,
        privacyNoticeUri: null,
      ),
    ).called(1);
  });

  // AF-12a — no such scope.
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

  testWidgets('GivenAMissingScope_WhenBackTapped_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Back to scopes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // A 402: the account paying for the scope is suspended, which a retry
  // cannot change.
  testWidgets('GivenAPaymentRequiredScope_WhenOpened_ThenItIsUnavailable', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.paymentRequired,
          errors: <String>['This account is suspended.'],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Scope unavailable'), findsOneWidget);
    expect(
      find.text('The account paying for this scope is suspended.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Back to scopes'), findsOneWidget);
  });

  // AF-12b — the scope is not this caller's.
  testWidgets('GivenAForbiddenScope_WhenOpened_ThenTheRolePanelIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.forbidden, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Not available for your role'), findsOneWidget);
  });

  // AF-12c — the API's own errors, with the record left as it was.
  testWidgets('GivenARejectedUpdate_WhenSaved_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['A scope with that name already exists.'],
        ),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Globex',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('A scope with that name already exists.'), findsOneWidget);
  });

  testWidgets('GivenARejectedUpdate_WhenSaved_ThenTheInputIsKept', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const FailureResult<Scope>(
        Failure(kind: FailureKind.validation, errors: <String>['No.']),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Globex',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.widgetWithText(TextFormField, 'Globex'), findsOneWidget);
  });

  // AF-12d — a deleted scope is shown, marked, and read-only.
  testWidgets('GivenADeletedScope_WhenOpened_ThenItIsMarkedDeleted', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.textContaining('This scope is deleted'), findsOneWidget);
  });

  testWidgets('GivenADeletedScope_WhenOpened_ThenSavingIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsNothing);
  });

  // AF-12e — nothing changed, so there is nothing to save.
  testWidgets('GivenNoEdit_WhenRendered_ThenSaveIsDisabled', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save changes'),
          )
          .onPressed,
      isNull,
    );
    // …and says why, rather than leaving a greyed-out button to explain itself
    expect(find.text('No changes to save yet.'), findsOneWidget);
  });

  testWidgets('GivenAnEdit_WhenTyped_ThenTheNothingToSaveHintGoes', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Acme Renamed',
    );
    await tester.pumpAndSettle();

    // Then
    expect(find.text('No changes to save yet.'), findsNothing);
  });

  testWidgets('GivenAnEdit_WhenTyped_ThenSaveIsEnabled', (tester) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();

    // Then
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save changes'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('GivenACompactWindow_WhenRendered_ThenTheDetailIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: _compact);

    // Then
    expect(find.widgetWithText(TextFormField, 'Acme'), findsOneWidget);
  });

  testWidgets('GivenAMediumWindow_WhenRendered_ThenTheDetailIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, size: _medium);

    // Then
    expect(find.widgetWithText(TextFormField, 'Acme'), findsOneWidget);
  });

  testWidgets('GivenTheDarkTheme_WhenRendered_ThenTheDetailIsStillShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.widgetWithText(TextFormField, 'Acme'), findsOneWidget);
  });

  // AF-13e — a Scope Admin never sees either control.
  testWidgets('GivenAScopeAdmin_WhenOpened_ThenDeletionIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, role: 2);

    // Then
    expect(find.widgetWithText(OutlinedButton, 'Delete scope'), findsNothing);
    expect(
      find.widgetWithText(FilledButton, 'Delete permanently'),
      findsNothing,
    );
  });

  testWidgets('GivenASystemAdmin_WhenOpened_ThenDeletionIsOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(OutlinedButton, 'Delete scope'), findsOneWidget);
  });

  testWidgets('GivenADeletedScope_WhenOpened_ThenDeletionIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(OutlinedButton, 'Delete scope'), findsNothing);
  });

  testWidgets('GivenTheDeleteControl_WhenTapped_ThenConfirmationIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Delete this scope?'), findsOneWidget);
    // The API has no restore endpoint, so the dialog must not promise one
    expect(find.textContaining('the API can restore'), findsNothing);
    expect(
      find.textContaining('Only an operator can restore it'),
      findsOneWidget,
    );
  });

  testWidgets('GivenAConfirmedDeletion_WhenConfirmed_ThenTheScopeIsDeleted', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.delete('scope-1')).called(1);
  });

  testWidgets('GivenADeletedScope_WhenDeleted_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // AF-13a — the dialog closes and nothing is sent.
  testWidgets('GivenTheDeleteDialog_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.delete(any()));
  });

  // AF-13b — the API refused, and the scope stays open.
  testWidgets('GivenARefusedDeletion_WhenConfirmed_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(
      const FailureResult<void>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['The scope still holds users.'],
        ),
      ),
    );
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('The scope still holds users.'), findsOneWidget);
  });

  // AF-13c — the confirm control stays disabled until the name matches.
  testWidgets('GivenTheHardDeleteDialog_WhenOpened_ThenConfirmIsDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );
    await tester.pumpAndSettle();

    // Then
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Delete permanently').last,
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenAMistypedName_WhenTyped_ThenConfirmStaysDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.enterText(find.byType(TextField).last, 'acme');
    await tester.pumpAndSettle();

    // Then
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Delete permanently').last,
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenTheTypedName_WhenItMatches_ThenTheScopeIsErased', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerHardDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Acme');
    await tester.pumpAndSettle();

    // When
    await tester.tap(
      find.widgetWithText(FilledButton, 'Delete permanently').last,
    );
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.hardDelete('scope-1')).called(1);
  });

  // AF-13d — already deleted is the outcome that was asked for.
  testWidgets('GivenAnAlreadyDeletedScope_WhenDeleted_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(
      const FailureResult<void>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // The API holds scope updates to a System Admin, so a Scope Admin reads the
  // name and description rather than being offered a save it would refuse.
  testWidgets('GivenAScopeAdmin_WhenOpened_ThenNoSaveIsOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester, role: 2);

    // Then
    expect(find.text('Save changes'), findsNothing);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.widgetWithText(TextFormField, 'Name'),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
  });
  TextField nameField(WidgetTester tester) => tester.widget<TextField>(
    find.descendant(
      of: find.widgetWithText(TextFormField, 'Name'),
      matching: find.byType(TextField),
    ),
  );

  // A record is read until the person asks to change it.
  testWidgets('GivenAScope_WhenOpened_ThenItsFieldsAreReadOnly', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(nameField(tester).readOnly, isTrue);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Save changes'), findsNothing);
  });

  testWidgets('GivenEditPressed_WhenRendered_ThenTheFieldsAreEditable', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);

    // When
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    expect(nameField(tester).readOnly, isFalse);
    expect(find.widgetWithText(OutlinedButton, 'Cancel'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('GivenAnEdit_WhenCancelled_ThenTheRecordIsRestored', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    expect(nameField(tester).controller!.text, 'Acme');
    expect(nameField(tester).readOnly, isTrue);
    verifyNever(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        description: any(named: 'description'),
        defaultLegalBasis: any(named: 'defaultLegalBasis'),
        privacyNoticeUri: any(named: 'privacyNoticeUri'),
      ),
    );
  });

  testWidgets('GivenAnEdit_WhenSaved_ThenTheRecordIsReadOnlyAgain', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme Ltd', description: 'The first tenant'),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Saved.'), findsOneWidget);
    expect(nameField(tester).readOnly, isTrue);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('GivenARefusedSave_WhenCancelled_ThenTheRefusalGoes', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const FailureResult<Scope>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['A scope with this name already exists.'],
        ),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Globex',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('A scope with this name already exists.'), findsNothing);
  });

  // Owner identifiers mean nothing to a reader.
  testWidgets('GivenAnOwnedScope_WhenOpened_ThenTheOwnersAreCounted', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));

    // When
    await pump(tester);

    // Then
    expect(find.text('1 owner. Open Owners below to see who.'), findsOneWidget);
    expect(find.text('person-1'), findsNothing);
  });

  testWidgets('GivenAnUnsavedEdit_WhenLeavingBack_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byTooltip('Back to scopes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsOneWidget);
  });

  testWidgets('GivenAnUnsavedEdit_WhenDiscarded_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Scopes'),
      ),
    );
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // Nothing typed is nothing to lose, so leaving does not ask.
  testWidgets('GivenAnEditWithNoChange_WhenLeavingBack_ThenItLeavesAtOnce', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byTooltip('Back to scopes'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsNothing);
    expect(find.text('listing'), findsOneWidget);
  });

  /// Opens the edit and changes the name, which is an unsaved edit.
  Future<void> editTheName(WidgetTester tester) async {
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Acme'),
      'Acme Ltd',
    );
    await tester.pumpAndSettle();
  }

  // #156 — Android's Back is a way off the screen too.
  testWidgets('GivenAnUnsavedEdit_WhenSystemBackIsPressed_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);

    // When
    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(handled, isTrue);
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Keep editing'));
    await tester.pumpAndSettle();
    expect(nameField(tester).controller!.text, 'Acme Ltd');
    expect(router.state.uri.path, '/scopes/scope-1');
  });

  testWidgets('GivenAnUnsavedEdit_WhenSystemBackIsDiscarded_ThenListingShows', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // On the web a browser Back is a route change, which the route asks about.
  testWidgets('GivenAnUnsavedEdit_WhenTheRouteChanges_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);

    // When
    router.go('/scopes');
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsOneWidget);
  });

  // Saving ends the edit, so there is nothing left to lose.
  testWidgets('GivenASavedEdit_WhenSystemBackIsPressed_ThenItLeavesAtOnce', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerUpdateWith(
      const Success<Scope>(
        Scope(id: 'scope-1', name: 'Acme Ltd', description: 'The first tenant'),
      ),
    );
    await pump(tester);
    await editTheName(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // When
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsNothing);
    expect(find.text('listing'), findsOneWidget);
  });

  // The edit went with the scope, so the way back to the listing asks nothing.
  testWidgets('GivenAnUnsavedEdit_WhenTheScopeIsDeleted_ThenItLeavesAtOnce', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await editTheName(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete scope'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsNothing);
    expect(find.text('listing'), findsOneWidget);
  });

  // #156 — the scope's own screens open over it, and what they change shows
  // when the person comes back.
  testWidgets('GivenOneOfTheScopesScreens_WhenLeft_ThenTheScopeIsReadAgain', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();

    // When
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(router.state.uri.path, '/scopes/scope-1');
    verify(
      () => repository.getById(
        'scope-1',
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).called(2);
  });

  // The record stays on screen while it is read again, so neither the
  // placeholder flashes nor the scroll position is lost.
  testWidgets('GivenOneOfTheScopesScreens_WhenLeft_ThenTheScopeStaysShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();
    final held = Completer<Result<Scope>>();
    when(
      () => repository.getById(
        any(),
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).thenAnswer((_) => held.future);

    // When
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Then
    expect(router.state.uri.path, '/scopes/scope-1');
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(nameField(tester).controller!.text, 'Acme');
    held.complete(const Success<Scope>(_acme));
    await tester.pumpAndSettle();
  });

  // An edit waiting underneath is not read over.
  testWidgets('GivenAnUnsavedEdit_WhenOneOfItsScreensIsLeft_ThenTheEditStays', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();

    // When
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(nameField(tester).controller!.text, 'Acme Ltd');
    verify(
      () => repository.getById(
        'scope-1',
        includeDeleted: any(named: 'includeDeleted'),
      ),
    ).called(1);
  });

  // A screen over this one may read the scope again (the Google users listing
  // does); what was typed stays.
  testWidgets('GivenAnUnsavedEdit_WhenTheScopeIsReadAgain_ThenTheTypingStays', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);
    // A fresh read is a new record, not the one the fields were seeded from.
    answerGetWith(
      Success<Scope>(
        Scope(
          id: _acme.id,
          name: _acme.name,
          description: _acme.description,
          googleSignInEnabled: _acme.googleSignInEnabled,
          ownerIds: _acme.ownerIds,
        ),
      ),
    );

    // When
    await container
        .read(scopeDetailControllerProvider('scope-1').notifier)
        .load();
    await tester.pumpAndSettle();

    // Then
    expect(nameField(tester).controller!.text, 'Acme Ltd');
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsOneWidget);
  });

  // #156 — with screens nested, an edit can wait under the one on top, and
  // signing out from there loses it too.
  testWidgets('GivenAnEditUnderAnotherScreen_WhenSigningOut_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Scope>(_acme));
    await pump(tester);
    await editTheName(tester);
    await tester.tap(find.widgetWithText(ListTile, 'Owners'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsOneWidget);
  });

  // UC-82: a frozen scope is billed again to the account of one of its owners.
  testWidgets(
    'GivenAFrozenBilledScope_WhenASystemAdminMovesIt_ThenMoveScopeIsCalled',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_frozen));
      when(
        () => accounts.list(
          page: any(named: 'page'),
          pageSize: any(named: 'pageSize'),
          status: any(named: 'status'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<CustomerAccount>>(
          envelope.Page<CustomerAccount>(
            items: <CustomerAccount>[
              _account('account-old'),
              _account('account-2', personId: 'person-2', name: 'Grace Hopper'),
              _account('account-9', personId: 'person-9', name: 'Alan Turing'),
            ],
            pageNumber: 1,
            pageSize: 100,
            totalItems: 3,
            totalPages: 1,
          ),
        ),
      );
      when(() => accounts.moveScope(any(), any()))
          .thenAnswer((_) async => const Success<void>(null));
      await pump(tester);

      // When
      await tapAfterScrolling(tester, find.byKey(ScopeDetailScreen.moveKey));
      await tester.pumpAndSettle();

      // Then — only an owner's account is offered
      expect(find.text('Alan Turing'), findsNothing);
      await tester.tap(find.text('Grace Hopper'));
      await tester.pumpAndSettle();
      verify(() => accounts.moveScope('scope-1', 'account-2')).called(1);
      verify(
        () => repository.getById(
          'scope-1',
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).called(greaterThanOrEqualTo(2));
    },
  );

  testWidgets('GivenAScopeWithItsHolder_ThenMoveIsNotOffered', (tester) async {
    // Given
    answerGetWith(
      const Success<Scope>(
        Scope(
          id: 'scope-1',
          name: 'Acme',
          description: '',
          customerAccountId: 'account-1',
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.byKey(ScopeDetailScreen.moveKey), findsNothing);
  });

  testWidgets(
    'GivenAScopeAdmin_WhenAFrozenScopeIsOpened_ThenMoveIsNotOffered',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_frozen));

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-1');

      // Then
      expect(find.byKey(ScopeDetailScreen.moveKey), findsNothing);
    },
  );

  // Spec §6.2: a customer updates and logically deletes the scopes their own
  // account pays for, so one at their plan's limit can free a place.
  testWidgets(
    'GivenTheCustomerWhoPaysForTheScope_WhenOpened_ThenTheyMayEditAndDeleteIt',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_billed));
      when(() => accounts.mine()).thenAnswer(
        (_) async => Success<CustomerAccount>(_account('account-1')),
      );

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-1', customer: true);

      // Then
      expect(find.text('Edit'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Delete scope'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Delete permanently'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'GivenACustomerCoOwningAnotherAccountsScope_WhenOpened_ThenItIsReadOnly',
    (tester) async {
      // Given
      answerGetWith(const Success<Scope>(_billed));
      when(() => accounts.mine()).thenAnswer(
        (_) async => Success<CustomerAccount>(_account('account-2')),
      );

      // When
      await pump(tester, role: 2, ownedScopeIds: 'scope-1', customer: true);

      // Then
      expect(find.text('Edit'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Delete scope'), findsNothing);
    },
  );

  group('a suspended scope', () {
    Future<void> openAsHolder(WidgetTester tester) async {
      answerGetWith(const Success<Scope>(_suspended));
      when(() => accounts.mine()).thenAnswer(
        (_) async => Success<CustomerAccount>(_account('account-1')),
      );
      await pump(tester, role: 2, ownedScopeIds: 'scope-1', customer: true);
    }

    testWidgets(
      'GivenASuspendedScope_WhenTheHolderOpensIt_ThenTheNoticeShowsAndEditIsHidden',
      (tester) async {
        // Given / When
        await openAsHolder(tester);

        // Then
        expect(find.text(_suspendedNotice), findsOneWidget);
        expect(find.text('Edit'), findsNothing);
      },
    );

    testWidgets('GivenASuspendedScope_WhenTheHolderOpensIt_ThenDeleteStays', (
      tester,
    ) async {
      // Given / When
      await openAsHolder(tester);
      await tester.ensureVisible(find.text('Delete scope'));

      // Then
      expect(
        find.widgetWithText(OutlinedButton, 'Delete scope'),
        findsOneWidget,
      );
    });

    testWidgets(
      'GivenASuspendedScope_WhenASystemAdminOpensIt_ThenTheNoticeShowsAndEditStays',
      (tester) async {
        // Given
        answerGetWith(const Success<Scope>(_suspended));

        // When
        await pump(tester);

        // Then
        expect(find.text(_suspendedNotice), findsOneWidget);
        expect(find.text('Edit'), findsOneWidget);
      },
    );
  });
}
