import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/auth/domain/session.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account.dart';
import 'package:heimdall_ui/features/customer_accounts/domain/customer_account_repository.dart';
import 'package:heimdall_ui/features/persons/domain/person.dart';
import 'package:heimdall_ui/features/persons/domain/person_repository.dart';
import 'package:heimdall_ui/features/persons/presentation/person_detail_screen.dart';
import 'package:heimdall_ui/features/profile/presentation/profile_controller.dart';
import 'package:heimdall_ui/shared/forms/unsaved_changes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockPersonRepository extends Mock implements PersonRepository {}

class _MockCustomerAccountRepository extends Mock
    implements CustomerAccountRepository {}

const _ada = Person(
  id: 'person-1',
  name: 'Ada',
  email: 'ada@example.com',
  role: Role.user,
  scopeId: 'scope-1',
);

const _protected = Person(
  id: 'person-1',
  name: 'Ada',
  email: 'ada@example.com',
  role: Role.user,
  scopeId: 'scope-1',
  twoFactorEnabled: true,
);

const _deleted = Person(
  id: 'person-1',
  name: 'Ada',
  email: 'ada@example.com',
  role: Role.user,
  isDeleted: true,
);

/// A Scope Admin co-owning the scope: visible to another owner, but theirs
/// alone (or a System Admin's) to change.
const _coOwner = Person(
  id: 'person-1',
  name: 'Grace',
  email: 'grace@example.com',
  role: Role.scopeAdmin,
);

const Size _compact = Size(400, 900);
const Size _medium = Size(800, 900);
const Size _expanded = Size(1400, 900);

void main() {
  late _MockPersonRepository repository;
  late _MockCustomerAccountRepository accounts;
  late InMemoryTokenStore store;
  late GoRouter router;

  Future<void> pump(
    WidgetTester tester, {
    Size size = _expanded,
    ThemeData? theme,
    String signedInAs = 'person-9',
    int role = 1,
    String initialLocation = '/scopes/scope-1/persons/person-1',
  }) async {
    router = GoRouter(
      initialLocation: initialLocation,
      // Nested and guarded as the app's own router is (#156).
      routes: <RouteBase>[
        GoRoute(
          path: '/scopes/:scopeId/persons',
          builder: (context, state) => const Scaffold(body: Text('listing')),
          routes: <RouteBase>[
            GoRoute(
              path: ':personId',
              builder: (context, state) => PersonDetailScreen(
                scopeId: state.pathParameters['scopeId']!,
                personId: state.pathParameters['personId']!,
              ),
              onExit: confirmLeaveWithUnsavedChanges,
            ),
          ],
        ),
        GoRoute(
          path: '/system-admins',
          builder: (context, state) =>
              const Scaffold(body: Text('system admins')),
          routes: <RouteBase>[
            GoRoute(
              path: ':personId',
              builder: (context, state) => PersonDetailScreen(
                personId: state.pathParameters['personId']!,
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
      token: testToken(testJwt(sub: signedInAs, role: role)),
      overrides: <Override>[
        personRepositoryProvider.overrideWithValue(repository),
        customerAccountRepositoryProvider.overrideWithValue(accounts),
      ],
    );
  }

  void answerGetWith(Result<Person> result) {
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

  void answerUpdateWith(Result<Person> result) {
    when(
      () => repository.update(
        id: any(named: 'id'),
        name: any(named: 'name'),
        email: any(named: 'email'),
        roleId: any(named: 'roleId'),
        currentPassword: any(named: 'currentPassword'),
        twoFactorCode: any(named: 'twoFactorCode'),
      ),
    ).thenAnswer((_) async => result);
  }

  setUp(() {
    accounts = _MockCustomerAccountRepository();
    when(
      () => accounts.deletionImpact(
        personId: any(named: 'personId'),
        permanent: any(named: 'permanent'),
      ),
    ).thenAnswer((_) async => const Success<DeletionImpact>(DeletionImpact()));
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockPersonRepository();
    store = InMemoryTokenStore();
  });

  testWidgets('GivenAPerson_WhenOpened_ThenTheRecordIsShown', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(TextFormField, 'Ada'), findsOneWidget);
  });

  testWidgets('GivenAPerson_WhenOpened_ThenTheirFactsAreShown', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester);

    // Then
    expect(find.text('User'), findsOneWidget);
    expect(find.text('scope-1'), findsOneWidget);
  });

  testWidgets('GivenASecondFactor_WhenOpened_ThenItIsReported', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_protected));

    // When
    await pump(tester);

    // Then
    expect(find.text('Two-factor authentication'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('GivenNoSecondFactor_WhenOpened_ThenItIsReportedAsOff', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester);

    // Then
    expect(find.text('Off'), findsOneWidget);
  });

  testWidgets('GivenAnEdit_WhenSaved_ThenTheNewValuesAreSent', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerUpdateWith(
      const Success<Person>(
        Person(
          id: 'person-1',
          name: 'Ada L',
          email: 'ada@example.com',
          role: Role.user,
        ),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(find.widgetWithText(TextFormField, 'Ada'), 'Ada L');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.update(
        id: 'person-1',
        name: 'Ada L',
        email: 'ada@example.com',
      ),
    ).called(1);
  });

  // FR-AU-16 is about your own address: an administrator changing somebody
  // else's is not asked for a password, and sends none.
  testWidgets(
    'GivenSomebodyElsesRecord_WhenTheEmailIsChanged_ThenNoPasswordIsAsked',
    (tester) async {
      // Given
      answerGetWith(const Success<Person>(_ada));
      answerUpdateWith(
        const Success<Person>(
          Person(
            id: 'person-1',
            name: 'Ada',
            email: 'new@example.com',
            role: Role.user,
          ),
        ),
      );
      await pump(tester, signedInAs: 'person-9');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      // When
      await tester.enterText(
        find.widgetWithText(TextFormField, 'ada@example.com'),
        'new@example.com',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
      await tester.pumpAndSettle();

      // Then
      expect(find.text('Current password'), findsNothing);
      verify(
        () => repository.update(
          id: 'person-1',
          name: 'Ada',
          email: 'new@example.com',
          roleId: any(named: 'roleId'),
          currentPassword: null,
          twoFactorCode: null,
        ),
      ).called(1);
    },
  );

  // FR-AU-16 — your own address is changed from your profile, which asks for
  // the password and signs you in again; here it is not editable.
  testWidgets('GivenYourOwnRecord_WhenEditing_ThenTheEmailIsNotEditable', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester, signedInAs: 'person-1');

    // When
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    final email = tester.widget<TextField>(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'ada@example.com'),
        matching: find.byType(TextField),
      ),
    );
    expect(email.readOnly, isTrue);
    expect(
      find.textContaining('Change your email address from your profile'),
      findsOneWidget,
    );
    // The field says so itself, where the person is looking.
    expect(
      find.text('Change your own email from your profile.'),
      findsOneWidget,
    );
  });

  // AF-18a — no such person.
  testWidgets('GivenAMissingPerson_WhenOpened_ThenNotFoundIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Person>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Person not found'), findsOneWidget);
  });

  testWidgets('GivenAMissingPerson_WhenBackTapped_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Person>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );
    await pump(tester);

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Back to the listing'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // AF-18b — the person is out of this role's reach.
  testWidgets('GivenAForbiddenPerson_WhenOpened_ThenTheRolePanelIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Person>(
        Failure(kind: FailureKind.forbidden, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Not available for your role'), findsOneWidget);
  });

  // AF-18c — the API's own errors, with the typed input kept.
  testWidgets('GivenARejectedUpdate_WhenSaved_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerUpdateWith(
      const FailureResult<Person>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['That email address is already registered.'],
        ),
      ),
    );
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(
      find.widgetWithText(TextFormField, 'ada@example.com'),
      'taken@example.com',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    // Then
    expect(
      find.text('That email address is already registered.'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(TextFormField, 'taken@example.com'),
      findsOneWidget,
    );
  });

  // AF-18d — a deleted person is shown, marked, and read-only.
  testWidgets('GivenADeletedPerson_WhenOpened_ThenTheyAreMarkedDeleted', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.textContaining('This person is deleted'), findsOneWidget);
  });

  testWidgets('GivenADeletedPerson_WhenOpened_ThenSavingIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(FilledButton, 'Save changes'), findsNothing);
  });

  // AF-18e — your own record says so, and the role is not editable anywhere.
  testWidgets('GivenYourOwnRecord_WhenOpened_ThenItSaysSo', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, signedInAs: 'person-1');

    // Then
    expect(find.textContaining('This is your own record'), findsOneWidget);
  });

  testWidgets('GivenSomebodyElsesRecord_WhenOpened_ThenNoSelfNoticeIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, signedInAs: 'person-9');

    // Then
    expect(find.textContaining('This is your own record'), findsNothing);
  });

  testWidgets('GivenAnyRecord_WhenOpened_ThenTheRoleIsNotEditable', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, signedInAs: 'person-1');

    // Then
    expect(find.byType(DropdownButtonFormField<Role>), findsNothing);
  });

  testWidgets('GivenNoEdit_WhenRendered_ThenSaveIsDisabled', (tester) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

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
  });

  testWidgets('GivenACompactWindow_WhenRendered_ThenTheDetailIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, size: _compact);

    // Then
    expect(find.widgetWithText(TextFormField, 'Ada'), findsOneWidget);
  });

  testWidgets('GivenAMediumWindow_WhenRendered_ThenTheDetailIsShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, size: _medium);

    // Then
    expect(find.widgetWithText(TextFormField, 'Ada'), findsOneWidget);
  });

  testWidgets('GivenTheDarkTheme_WhenRendered_ThenTheDetailIsStillShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.widgetWithText(TextFormField, 'Ada'), findsOneWidget);
  });

  testWidgets('GivenASystemAdmin_WhenOpened_ThenBothDeletionsAreOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester);

    // Then
    expect(
      find.widgetWithText(OutlinedButton, 'Delete person'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Delete permanently'),
      findsOneWidget,
    );
  });

  // AF-19e — a Scope Admin never sees the permanent deletion.
  testWidgets('GivenAScopeAdmin_WhenOpened_ThenOnlyTheLogicalOneIsOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, role: 2);

    // Then
    expect(
      find.widgetWithText(OutlinedButton, 'Delete person'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Delete permanently'),
      findsNothing,
    );
  });

  // UI-36 — who is offered the account emails.
  testWidgets(
    'GivenAScopeAdminViewingAUser_WhenOpened_ThenAccountEmailsIsOffered',
    (tester) async {
      // Given
      answerGetWith(const Success<Person>(_ada));

      // When
      await pump(tester, role: 2);

      // Then
      expect(find.text('Account emails'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAScopeAdminViewingAnotherScopeAdmin_WhenOpened_ThenAccountEmailsIsNotOffered',
    (tester) async {
      // Given
      answerGetWith(const Success<Person>(_coOwner));

      // When
      await pump(tester, role: 2);

      // Then
      expect(find.text('Account emails'), findsNothing);
    },
  );

  testWidgets(
    'GivenTheCallersOwnRecord_WhenOpened_ThenAccountEmailsIsNotOffered',
    (tester) async {
      // Given
      answerGetWith(const Success<Person>(_ada));

      // When
      await pump(tester, signedInAs: 'person-1');

      // Then
      expect(find.text('Account emails'), findsNothing);
    },
  );

  testWidgets('GivenADeletedPerson_WhenOpened_ThenAccountEmailsIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.text('Account emails'), findsNothing);
  });

  testWidgets(
    'GivenASystemAdminViewingAScopeAdmin_WhenOpened_ThenAccountEmailsIsOffered',
    (tester) async {
      // Given
      answerGetWith(const Success<Person>(_coOwner));

      // When
      await pump(tester);

      // Then
      expect(find.text('Account emails'), findsOneWidget);
    },
  );

  // AF-36c — the refusal stays on screen while the person is reloaded.
  testWidgets(
    'GivenTheAddressIsAlreadyVerified_WhenResendIsRefused_ThenTheMessageStaysAndTheActionGoes',
    (tester) async {
      // Given
      const unverified = Person(
        id: 'person-1',
        name: 'Ada',
        email: 'ada@example.com',
        role: Role.user,
        scopeId: 'scope-1',
        emailVerified: false,
      );
      const verified = Person(
        id: 'person-1',
        name: 'Ada',
        email: 'ada@example.com',
        role: Role.user,
        scopeId: 'scope-1',
      );
      answerGetWith(const Success<Person>(unverified));
      when(() => repository.sendVerificationEmail('person-1')).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['The email address is already verified.'],
          ),
        ),
      );
      await pump(tester);
      final reload = Completer<Result<Person>>();
      when(
        () => repository.getById(
          any(),
          includeDeleted: any(named: 'includeDeleted'),
        ),
      ).thenAnswer((_) => reload.future);

      // When
      await tapAfterScrolling(tester, find.text('Resend verification email'));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Send'),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Then — no spinner while the person is read again
      expect(find.byType(CircularProgressIndicator), findsNothing);
      reload.complete(const Success<Person>(verified));
      await tester.pumpAndSettle();
      expect(
        find.text('The email address is already verified.'),
        findsOneWidget,
      );
      expect(find.text('Resend verification email'), findsNothing);
      expect(find.text('Send password reset'), findsOneWidget);
    },
  );

  // AF-36c must not undo what the admin has typed and not yet saved.
  testWidgets(
    'GivenAnUnsavedEdit_WhenResendIsRefusedAndTheReloadLands_ThenTheTypedNameStays',
    (tester) async {
      // Given
      const unverified = Person(
        id: 'person-1',
        name: 'Ada',
        email: 'ada@example.com',
        role: Role.user,
        scopeId: 'scope-1',
        emailVerified: false,
      );
      answerGetWith(const Success<Person>(unverified));
      when(() => repository.sendVerificationEmail('person-1')).thenAnswer(
        (_) async => const FailureResult<void>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['The email address is already verified.'],
          ),
        ),
      );
      await pump(tester);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ada'),
        'Ada L',
      );
      await tester.pumpAndSettle();
      answerGetWith(
        const Success<Person>(
          Person(
            id: 'person-1',
            name: 'Ada',
            email: 'ada@example.com',
            role: Role.user,
            scopeId: 'scope-1',
          ),
        ),
      );

      // When
      await tapAfterScrolling(tester, find.text('Resend verification email'));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Send'),
        ),
      );
      await tester.pumpAndSettle();

      // Then
      expect(find.text('Resend verification email'), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Ada L'), findsOneWidget);
    },
  );

  // AF-19d — the controls are disabled on your own record.
  testWidgets('GivenYourOwnRecord_WhenOpened_ThenDeletionIsDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, signedInAs: 'person-1');

    // Then
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Delete person'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenYourOwnRecord_WhenOpened_ThenTheReasonIsStated', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));

    // When
    await pump(tester, signedInAs: 'person-1');

    // Then
    expect(
      find.text('You cannot delete your own account from here.'),
      findsOneWidget,
    );
  });

  // AF-18d — a deleted person has nothing left to delete.
  testWidgets('GivenADeletedPerson_WhenOpened_ThenDeletionIsNotOffered', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_deleted));

    // When
    await pump(tester);

    // Then
    expect(find.widgetWithText(OutlinedButton, 'Delete person'), findsNothing);
  });

  testWidgets('GivenTheDeleteControl_WhenTapped_ThenConfirmationIsAsked', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // Then
    expect(find.text('Delete Ada?'), findsOneWidget);
  });

  testWidgets('GivenTheDeleteDialog_WhenOpened_ThenItSaysTheDataIsAnonymised', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // Then
    expect(
      find.textContaining(
        'After 90 days, their personal data is anonymised and cannot be '
        'restored.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GivenAConfirmedDeletion_WhenConfirmed_ThenThePersonIsDeleted', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.delete('person-1')).called(1);
  });

  testWidgets('GivenADeletedPerson_WhenDeleted_ThenTheListingOpens', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('listing'), findsOneWidget);
  });

  // AF-19a — the dialog closes and nothing is sent.
  testWidgets('GivenTheDeleteDialog_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.delete(any()));
  });

  // AF-19b — the API refused, and the person stays open.
  testWidgets('GivenARefusedDeletion_WhenConfirmed_ThenApiErrorsAreShown', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerDeleteWith(
      const FailureResult<void>(
        Failure(
          kind: FailureKind.validation,
          errors: <String>['They are the last owner of a scope.'],
        ),
      ),
    );
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('They are the last owner of a scope.'), findsOneWidget);
  });

  // AF-19c — the confirm control stays disabled until the address matches.
  testWidgets('GivenTheHardDeleteDialog_WhenOpened_ThenConfirmIsDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );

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

  testWidgets('GivenAMistypedEmail_WhenTyped_ThenConfirmStaysDisabled', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );

    // When
    await tester.enterText(find.byType(TextField).last, 'ADA@example.com');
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

  testWidgets('GivenTheTypedEmail_WhenItMatches_ThenThePersonIsErased', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerHardDeleteWith(const Success<void>(null));
    await pump(tester);
    await tapAfterScrolling(
      tester,
      find.widgetWithText(FilledButton, 'Delete permanently'),
    );
    await tester.enterText(find.byType(TextField).last, 'ada@example.com');
    await tester.pumpAndSettle();

    // When
    await tester.tap(
      find.widgetWithText(FilledButton, 'Delete permanently').last,
    );
    await tester.pumpAndSettle();

    // Then
    verify(() => repository.hardDelete('person-1')).called(1);
  });

  // The API refuses a Scope Admin's update or deletion of a co-owner, so
  // neither is offered.
  testWidgets('GivenACoOwner_WhenAScopeAdminOpensThem_ThenItIsReadOnly', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_coOwner));

    // When
    await pump(tester, role: 2);

    // Then
    expect(find.text('Save changes'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Delete person'), findsNothing);
  });

  testWidgets('GivenACoOwner_WhenASystemAdminOpensThem_ThenItIsEditable', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_coOwner));

    // When
    await pump(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Save changes'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Delete person'),
      findsOneWidget,
    );
  });

  // UI-38 — a person reached from the System Admins list has no scope.
  const grace = Person(
    id: 'person-1',
    name: 'Grace',
    email: 'grace@example.com',
    role: Role.systemAdmin,
  );

  testWidgets('GivenNoScope_WhenOpened_ThenBackGoesToSystemAdmins', (
    tester,
  ) async {
    // Given — a System Admin (role 1) opens another System Admin
    answerGetWith(const Success<Person>(grace));
    await pump(tester, initialLocation: '/system-admins/person-1');

    // When
    await tester.tap(find.byTooltip('Back to System Admins'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('system admins'), findsOneWidget);
  });

  testWidgets('GivenNoScope_WhenPersonIsNotFound_ThenBackSaysSystemAdmins', (
    tester,
  ) async {
    // Given
    answerGetWith(
      const FailureResult<Person>(
        Failure(kind: FailureKind.notFound, errors: <String>[]),
      ),
    );

    // When
    await pump(tester, initialLocation: '/system-admins/person-1');

    // Then
    expect(
      find.widgetWithText(FilledButton, 'Back to System Admins'),
      findsOneWidget,
    );
  });

  testWidgets('GivenNoScope_WhenOwnRecordOpened_ThenItStaysProtected', (
    tester,
  ) async {
    // Given — the signed-in System Admin opens themselves
    answerGetWith(const Success<Person>(grace));

    // When
    await pump(
      tester,
      signedInAs: 'person-1',
      initialLocation: '/system-admins/person-1',
    );

    // Then — the own-record rules hold (AF-19d; UI-36 hides the card)
    expect(find.text('Account emails'), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Delete person'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('GivenNoScope_WhenDeleted_ThenSystemAdminsOpens', (tester) async {
    // Given
    answerGetWith(const Success<Person>(grace));
    answerDeleteWith(const Success<void>(null));
    await pump(tester, initialLocation: '/system-admins/person-1');
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('system admins'), findsOneWidget);
  });

  /// Opens the edit and changes the name, which is an unsaved edit.
  Future<void> editTheName(WidgetTester tester) async {
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Ada'), 'Ada L');
    await tester.pumpAndSettle();
  }

  // #156 — Android's Back is a way off the screen too.
  testWidgets('GivenAnUnsavedEdit_WhenSystemBackIsPressed_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    await pump(tester);
    await editTheName(tester);

    // When
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.text('listing'), findsOneWidget);
  });

  // The edit went with the person, so the way back asks nothing.
  testWidgets('GivenAnUnsavedEdit_WhenThePersonIsDeleted_ThenItLeavesAtOnce', (
    tester,
  ) async {
    // Given
    answerGetWith(const Success<Person>(_ada));
    answerDeleteWith(const Success<void>(null));
    await pump(tester);
    await editTheName(tester);

    // When
    await tapAfterScrolling(
      tester,
      find.widgetWithText(OutlinedButton, 'Delete person'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Discard your changes?'), findsNothing);
    expect(find.text('listing'), findsOneWidget);
  });

  testWidgets(
    'GivenACustomer_WhenTheirDeletionIsConfirmed_ThenWhatGoesIsListed',
    (tester) async {
      // Given
      when(() => accounts.deletionImpact(personId: 'person-1')).thenAnswer(
        (_) async => const Success<DeletionImpact>(
          DeletionImpact(
            deleted: <ScopeImpact>[
              ScopeImpact(id: 's1', name: 'Acme', users: 3, applications: 1),
            ],
            frozen: <ScopeImpact>[
              ScopeImpact(
                id: 's2',
                name: 'Globex',
                users: 4,
                applications: 0,
                otherOwners: <String>['Grace Hopper'],
              ),
            ],
          ),
        ),
      );
      answerGetWith(const Success<Person>(_ada));
      await pump(tester);

      // When
      await tapAfterScrolling(
        tester,
        find.widgetWithText(OutlinedButton, 'Delete person'),
      );

      // Then
      expect(find.text('Delete Ada?'), findsOneWidget);
      expect(find.text('Acme'), findsOneWidget);
      expect(find.textContaining('Grace Hopper'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenABlockingScope_WhenErasingPermanently_ThenItCannotBeConfirmed',
    (tester) async {
      // Given
      when(
        () => accounts.deletionImpact(personId: 'person-1', permanent: true),
      ).thenAnswer(
        (_) async => const Success<DeletionImpact>(
          DeletionImpact(
            blocking: <ScopeImpact>[
              ScopeImpact(id: 's3', name: 'Initech', users: 1, applications: 0),
            ],
          ),
        ),
      );
      answerGetWith(const Success<Person>(_ada));
      await pump(tester);

      // When
      await tapAfterScrolling(
        tester,
        find.widgetWithText(FilledButton, 'Delete permanently'),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        _ada.email,
      );
      await tester.pump();

      // Then
      expect(find.text('Initech'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Delete permanently').last,
            )
            .onPressed,
        isNull,
      );
    },
  );

  // UC-10's purge takes more than a logical deletion: the dialog reads its own
  // preview.
  testWidgets(
    'GivenACustomer_WhenErasingPermanently_ThenThePermanentImpactIsRead',
    (tester) async {
      // Given
      when(
        () => accounts.deletionImpact(personId: 'person-1', permanent: true),
      ).thenAnswer(
        (_) async => const Success<DeletionImpact>(
          DeletionImpact(
            deleted: <ScopeImpact>[
              ScopeImpact(id: 's4', name: 'Hooli', users: 7, applications: 0),
            ],
          ),
        ),
      );
      answerGetWith(const Success<Person>(_ada));
      await pump(tester);

      // When
      await tapAfterScrolling(
        tester,
        find.widgetWithText(FilledButton, 'Delete permanently'),
      );

      // Then
      expect(find.text('Hooli'), findsOneWidget);
      verify(
        () => accounts.deletionImpact(personId: 'person-1', permanent: true),
      ).called(1);
    },
  );
}
