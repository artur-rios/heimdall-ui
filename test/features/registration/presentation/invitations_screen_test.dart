import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/invitations_screen.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/jwt.dart';
import '../../../support/pump_app.dart';

class _MockRegistrationInvitationRepository extends Mock
    implements RegistrationInvitationRepository {}

class _MockScopeRepository extends Mock implements ScopeRepository {}

class _MockSystemSettingsRepository extends Mock
    implements SystemSettingsRepository {}

const _scope = ScopeTarget('s1');

final _ada = RegistrationInvitation(
  id: 'i1',
  email: 'ada@example.com',
  status: InvitationStatus.pending,
  createdAt: DateTime.utc(2026, 12, 1, 9),
  expiresAt: DateTime.utc(2026, 12, 8, 9),
  invitedByName: 'Grace Hopper',
);

final _alan = RegistrationInvitation(
  id: 'i2',
  email: 'alan@example.com',
  status: InvitationStatus.used,
  createdAt: DateTime.utc(2026, 11, 1, 9),
  expiresAt: DateTime.utc(2026, 11, 8, 9),
  usedAt: DateTime.utc(2026, 11, 2, 9),
);

envelope.Page<RegistrationInvitation> _page({
  List<RegistrationInvitation>? items,
}) {
  final list = items ?? <RegistrationInvitation>[_ada, _alan];

  return envelope.Page<RegistrationInvitation>(
    items: list,
    pageNumber: 1,
    pageSize: 20,
    totalItems: list.length,
    totalPages: 1,
  );
}

const String _revokeAda = 'Revoke the invitation to ada@example.com';

void main() {
  late _MockRegistrationInvitationRepository repository;
  late _MockScopeRepository scopes;
  late _MockSystemSettingsRepository settings;
  late InMemoryTokenStore store;

  setUpAll(() {
    registerFallbackValue(_scope);
  });

  Future<void> pump(
    WidgetTester tester, {
    InvitationTarget target = _scope,
    Size size = expandedWindow,
    ThemeData? theme,
  }) async {
    await pumpApp(
      tester,
      size: size,
      theme: theme,
      store: store,
      token: testToken(testJwt(role: 1)),
      overrides: <Override>[
        registrationInvitationRepositoryProvider.overrideWithValue(repository),
        scopeRepositoryProvider.overrideWithValue(scopes),
        systemSettingsRepositoryProvider.overrideWithValue(settings),
      ],
      routerFor: (_) => GoRouter(
        initialLocation: switch (target) {
          ScopeTarget(:final scopeId) => '/scopes/$scopeId/invitations',
          HeimdallTarget() => '/system-settings/invitations',
        },
        routes: <RouteBase>[
          GoRoute(
            path: '/scopes',
            builder: (context, state) => const Scaffold(body: Text('listing')),
          ),
          GoRoute(
            path: '/scopes/:scopeId',
            builder: (context, state) =>
                const Scaffold(body: Text('scope page')),
          ),
          GoRoute(
            path: '/scopes/:scopeId/invitations',
            builder: (context, state) => InvitationsScreen(
              target: ScopeTarget(state.pathParameters['scopeId']!),
            ),
          ),
          GoRoute(
            path: '/system-settings',
            builder: (context, state) =>
                const Scaffold(body: Text('system settings page')),
          ),
          GoRoute(
            path: '/system-settings/invitations',
            builder: (context, state) =>
                const InvitationsScreen(target: HeimdallTarget()),
          ),
        ],
      ),
    );
  }

  void answerListWith(Result<envelope.Page<RegistrationInvitation>> result) {
    when(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer((_) async => result);
  }

  void answerRevokeWith(Result<void> result) {
    when(() => repository.revoke(any(), any())).thenAnswer((_) async => result);
  }

  /// The table scrolls sideways, so the control is brought into view first.
  Future<void> tapAfterScrolling(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockRegistrationInvitationRepository();
    scopes = _MockScopeRepository();
    settings = _MockSystemSettingsRepository();
    when(() => settings.registrationMode())
        .thenAnswer((_) async => const Success(RegistrationMode.inviteOnly));
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async =>
          const Success<Scope>(Scope(id: 's1', name: 'Acme', description: '')),
    );
    store = InMemoryTokenStore();
  });

  testWidgets(
    'GivenInvitations_WhenOpened_ThenEmailStatusExpiresAndInvitedByAreShown',
    (tester) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

      // When
      await pump(tester);

      // Then
      for (final column in <String>[
        'Email',
        'Status',
        'Expires',
        'Invited by',
      ]) {
        expect(find.text(column), findsOneWidget, reason: column);
      }
      expect(find.text('ada@example.com'), findsOneWidget);
      expect(find.text('alan@example.com'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);
      // Alan's sender is withheld by the API.
      expect(find.text('—'), findsWidgets);
      expect(find.byType(DataTable), findsOneWidget);
    },
  );

  testWidgets('GivenAScopeTarget_WhenOpened_ThenTheScopeIsNamed', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

    // When
    await pump(tester);

    // Then
    expect(find.text('Invitations'), findsWidgets);
    expect(find.text('Acme'), findsOneWidget);
    verify(() => repository.list(_scope, pageNumber: 1)).called(1);
  });

  testWidgets('GivenHeimdallAsTheTarget_WhenOpened_ThenItsInvitationsShow', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

    // When
    await pump(tester, target: const HeimdallTarget());

    // Then
    expect(find.text('ada@example.com'), findsOneWidget);
    verify(() => repository.list(const HeimdallTarget(), pageNumber: 1))
        .called(1);
    verifyNever(
      () => scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
    );
  });

  testWidgets(
    'GivenAPendingAndAUsedInvitation_WhenOpened_ThenOnlyThePendingOneOffersRevoke',
    (tester) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

      // When
      await pump(tester);

      // Then
      expect(find.byTooltip(_revokeAda), findsOneWidget);
      expect(
        find.byTooltip('Revoke the invitation to alan@example.com'),
        findsNothing,
      );
    },
  );

  testWidgets('GivenAPendingInvitation_WhenRevokeIsTapped_ThenItAsksFirst', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    await pump(tester);

    // When
    await tapAfterScrolling(tester, find.byTooltip(_revokeAda));

    // Then
    expect(find.text('Revoke the invitation?'), findsOneWidget);
    expect(
      find.text('The code sent to ada@example.com stops working.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Revoke'), findsOneWidget);
  });

  testWidgets('GivenTheRevokeDialog_WhenCancelled_ThenNothingIsSent', (
    tester,
  ) async {
    // Given — AF-42j
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    await pump(tester);
    await tapAfterScrolling(tester, find.byTooltip(_revokeAda));

    // When
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Then
    verifyNever(() => repository.revoke(any(), any()));
  });

  testWidgets(
    'GivenTheRevokeDialog_WhenConfirmed_ThenItIsRevokedAndTheNoticeShows',
    (tester) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
      answerRevokeWith(const Success<void>(null));
      await pump(tester);
      await tapAfterScrolling(tester, find.byTooltip(_revokeAda));

      // When
      await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.revoke(_scope, 'i1')).called(1);
      expect(find.text('Invitation revoked.'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAConflictOnRevoke_WhenConfirmed_ThenTheApiMessageShowsOverTheReadList',
    (tester) async {
      // Given — AF-42h
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
      answerRevokeWith(
        const FailureResult<void>(
          Failure(
            kind: FailureKind.conflict,
            errors: <String>['This invitation is no longer pending.'],
          ),
        ),
      );
      await pump(tester);
      await tapAfterScrolling(tester, find.byTooltip(_revokeAda));

      // When
      await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
      await tester.pumpAndSettle();

      // Then
      expect(
        find.text('This invitation is no longer pending.'),
        findsOneWidget,
      );
      expect(find.text('Invitation revoked.'), findsNothing);
      verify(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).called(2);
    },
  );

  testWidgets('GivenARevokeInFlight_WhenRendered_ThenRevokeIsHeld', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    final revoked = Completer<Result<void>>();
    when(() => repository.revoke(any(), any()))
        .thenAnswer((_) => revoked.future);
    await pump(tester);
    await tapAfterScrolling(tester, find.byTooltip(_revokeAda));

    // When
    await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
    await tester.pump();

    // Then
    final button = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.block),
    );
    expect(button.onPressed, isNull);
    revoked.complete(const Success<void>(null));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'GivenTheStatusFilter_WhenPendingIsChosen_ThenPendingInvitationsAreRead',
    (tester) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
      await pump(tester);

      // When
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
      await tester.pumpAndSettle();

      // Then
      verify(
        () => repository.list(
          _scope,
          status: InvitationStatus.pending,
          pageNumber: 1,
        ),
      ).called(1);
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Pending'),
      );
      expect(chip.selected, isTrue);
    },
  );

  testWidgets('GivenTheStatusFilter_WhenOpened_ThenEveryStatusIsOffered', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

    // When
    await pump(tester);

    // Then
    for (final label in <String>[
      'All',
      'Pending',
      'Used',
      'Revoked',
      'Expired',
      'Exhausted',
    ]) {
      expect(
        find.widgetWithText(ChoiceChip, label),
        findsOneWidget,
        reason: label,
      );
    }
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
          .selected,
      isTrue,
    );
  });

  testWidgets('GivenNoInvitations_WhenOpened_ThenItSaysNoneWereSent', (
    tester,
  ) async {
    // Given — AF-42k
    answerListWith(
      Success<envelope.Page<RegistrationInvitation>>(
        _page(items: <RegistrationInvitation>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('No invitations sent yet.'), findsOneWidget);
  });

  testWidgets(
    'GivenAFilterWithNoMatch_WhenShowAllIsTapped_ThenTheFilterIsCleared',
    (tester) async {
      // Given — AF-42k
      answerListWith(
        Success<envelope.Page<RegistrationInvitation>>(
          _page(items: <RegistrationInvitation>[]),
        ),
      );
      await pump(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Revoked'));
      await tester.pumpAndSettle();
      expect(find.text('No revoked invitations.'), findsOneWidget);
      clearInteractions(repository);

      // When
      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();

      // Then
      verify(() => repository.list(_scope, pageNumber: 1)).called(1);
      expect(find.text('No invitations sent yet.'), findsOneWidget);
    },
  );

  testWidgets('GivenAFailedList_WhenRetried_ThenTheFilterIsAskedAgain', (
    tester,
  ) async {
    // Given — AF-42l
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    await pump(tester);
    answerListWith(
      const FailureResult<envelope.Page<RegistrationInvitation>>(
        Failure(kind: FailureKind.server, errors: <String>['Try later.']),
      ),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Expired'));
    await tester.pumpAndSettle();
    expect(find.text('Try later.'), findsOneWidget);
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    clearInteractions(repository);

    // When
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    // Then
    verify(
      () => repository.list(
        _scope,
        status: InvitationStatus.expired,
        pageNumber: 1,
      ),
    ).called(1);
  });

  testWidgets('GivenARefusedList_WhenOpened_ThenTheForbiddenStateIsShown', (
    tester,
  ) async {
    // Given — AF-42m
    answerListWith(
      const FailureResult<envelope.Page<RegistrationInvitation>>(
        Failure(
          kind: FailureKind.forbidden,
          errors: <String>['You are not an owner of the target scope.'],
        ),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(find.text('Not available for your role'), findsOneWidget);
    expect(find.text('Back to scopes'), findsOneWidget);
  });

  testWidgets('GivenAScopeTarget_WhenBackIsTapped_ThenTheScopeOpens', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    await pump(tester);

    // When
    await tester.tap(find.byTooltip('Back to the scope'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('scope page'), findsOneWidget);
  });

  testWidgets('GivenHeimdallAsTheTarget_WhenBackIsTapped_ThenSettingsOpen', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));
    await pump(tester, target: const HeimdallTarget());

    // When
    await tester.tap(find.byTooltip('Back to system settings'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('system settings page'), findsOneWidget);
  });

  for (final (name, size) in <(String, Size)>[
    ('Compact', compactWindow),
    ('Medium', mediumWindow),
  ]) {
    testWidgets('GivenA${name}Window_WhenListed_ThenTheInvitationsShow', (
      tester,
    ) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

      // When
      await pump(tester, size: size);

      // Then
      expect(find.text('ada@example.com'), findsOneWidget);
      expect(find.byTooltip(_revokeAda), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Exhausted'), findsOneWidget);
      expect(
        find.byType(DataTable),
        size == compactWindow ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('GivenALongEmailOnACompactWindow_WhenListed_ThenNothingOverflows', (
    tester,
  ) async {
    // Given
    const email =
        'a.very.long.address.for.an.invited.person@subdomain.example-company.com';
    expect(email.length, greaterThan(60));
    answerListWith(
      Success<envelope.Page<RegistrationInvitation>>(
        _page(
          items: <RegistrationInvitation>[
            RegistrationInvitation(
              id: 'i3',
              email: email,
              status: InvitationStatus.pending,
              createdAt: DateTime.utc(2026, 12, 1, 9),
              expiresAt: DateTime.utc(2026, 12, 8, 9),
              invitedByName: 'Grace Hopper',
            ),
          ],
        ),
      ),
    );

    // When
    await pump(tester, size: compactWindow);

    // Then
    expect(find.text(email), findsOneWidget);
    expect(find.byTooltip('Revoke the invitation to $email'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // FR-RI-26 — an application, not a person, sent it.
  testWidgets(
    'GivenAnApplicationsInvitation_WhenListed_ThenTheAppIsTheSender',
    (tester) async {
      // Given
      answerListWith(
        Success<envelope.Page<RegistrationInvitation>>(
          _page(
            items: <RegistrationInvitation>[
              RegistrationInvitation(
                id: 'i4',
                email: 'seller@example.com',
                status: InvitationStatus.pending,
                createdAt: DateTime.utc(2026, 12, 1, 9),
                expiresAt: DateTime.utc(2026, 12, 8, 9),
                invitedByApplicationName: 'Moneta',
              ),
            ],
          ),
        ),
      );

      // When
      await pump(tester);

      // Then
      expect(find.text('Moneta'), findsOneWidget);
      expect(find.byIcon(Icons.apps), findsOneWidget);
      expect(find.bySemanticsLabel('Application Moneta'), findsOneWidget);
    },
  );

  testWidgets('GivenTheDarkTheme_WhenListed_ThenTheInvitationsShow', (
    tester,
  ) async {
    // Given
    answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

    // When
    await pump(tester, theme: buildDarkTheme());

    // Then
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'GivenACustomerInvitation_WhenListed_ThenItsKindAndFreePlanShow',
    (tester) async {
      // Given
      answerListWith(
        Success<envelope.Page<RegistrationInvitation>>(
          envelope.Page<RegistrationInvitation>(
            items: <RegistrationInvitation>[
              RegistrationInvitation(
                id: 'i9',
                email: 'ada@example.com',
                status: InvitationStatus.pending,
                createdAt: DateTime.utc(2026, 12, 1),
                expiresAt: DateTime.utc(2026, 12, 8),
                kind: InvitationKind.customer,
                complimentaryPlan: 'growth',
              ),
            ],
            pageNumber: 1,
            pageSize: 20,
            totalItems: 1,
            totalPages: 1,
          ),
        ),
      );

      // When
      await pump(tester, target: const HeimdallTarget());

      // Then
      expect(find.text('Customer'), findsWidgets);
      expect(find.text('Growth, free'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenInvitations_WhenOpenedWide_ThenTheRowsAboveAndTheTableShareALeftEdge',
    (tester) async {
      // Given
      answerListWith(Success<envelope.Page<RegistrationInvitation>>(_page()));

      // When
      await pump(tester);

      // Then
      final table = tester.getTopLeft(find.byType(DataTable)).dx;
      expect(tester.getTopLeft(find.byType(ChoiceChip).first).dx, table);
      expect(tester.getTopLeft(find.byType(TextField).first).dx, table);
    },
  );
}
