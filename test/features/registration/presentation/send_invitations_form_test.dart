import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/network/envelope.dart' as envelope;
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/registration/domain/invitation_addresses.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation.dart';
import 'package:heimdall_ui/features/registration/domain/registration_invitation_repository.dart';
import 'package:heimdall_ui/features/registration/domain/registration_mode.dart';
import 'package:heimdall_ui/features/registration/domain/system_settings_repository.dart';
import 'package:heimdall_ui/features/registration/presentation/invitations_screen.dart';
import 'package:heimdall_ui/features/registration/presentation/send_invitations_form.dart';
import 'package:heimdall_ui/features/scopes/domain/scope.dart';
import 'package:heimdall_ui/features/scopes/domain/scope_repository.dart';
import 'package:heimdall_ui/features/scopes/presentation/scope_list_controller.dart';
import 'package:heimdall_ui/shared/formatting/date_time_format.dart';
import 'package:heimdall_ui/shared/widgets/failure_banner.dart';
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

const String _scopeClosed =
    "This scope isn't accepting invitations. Change its registration mode "
    'first.';

const String _heimdallClosed =
    "Heimdall isn't accepting invitations. Set Heimdall sign-up to Invite "
    'only first.';

final _sentToAda = InvitationSendResult(
  email: 'ada@example.com',
  outcome: InvitationSendOutcome.sent,
  expiresAt: DateTime.utc(2026, 12, 9, 9),
);

const _results = <InvitationSendResult>[
  InvitationSendResult(
    email: 'grace@example.com',
    outcome: InvitationSendOutcome.alreadyRegistered,
  ),
  InvitationSendResult(
    email: 'alan@example.com',
    outcome: InvitationSendOutcome.coolingDown,
  ),
  InvitationSendResult(
    email: 'not-an-address',
    outcome: InvitationSendOutcome.invalid,
  ),
];

envelope.Page<RegistrationInvitation> _page(
  List<RegistrationInvitation> items,
) => envelope.Page<RegistrationInvitation>(
  items: items,
  pageNumber: 1,
  pageSize: 20,
  totalItems: items.length,
  totalPages: 1,
);

void main() {
  late _MockRegistrationInvitationRepository repository;
  late _MockScopeRepository scopes;
  late _MockSystemSettingsRepository settings;
  late InMemoryTokenStore store;

  setUpAll(() {
    registerFallbackValue(_scope);
    registerFallbackValue(Duration.zero);
    registerFallbackValue(InvitationKind.customer);
    registerFallbackValue(DateTime.utc(2026));
  });

  void scopeModeIs(RegistrationMode mode) {
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => Success<Scope>(
        Scope(id: 's1', name: 'Acme', description: '', registrationMode: mode),
      ),
    );
  }

  void heimdallModeIs(RegistrationMode mode) {
    when(() => settings.registrationMode())
        .thenAnswer((_) async => Success<RegistrationMode>(mode));
  }

  void answerSendWith(Result<List<InvitationSendResult>> result) {
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
        kind: any(named: 'kind'),
        complimentaryPlan: any(named: 'complimentaryPlan'),
        complimentaryUntil: any(named: 'complimentaryUntil'),
      ),
    ).thenAnswer((_) async => result);
  }

  void verifyNothingSent() => verifyNever(
    () => repository.send(
      any(),
      emails: any(named: 'emails'),
      lifetime: any(named: 'lifetime'),
      kind: any(named: 'kind'),
      complimentaryPlan: any(named: 'complimentaryPlan'),
      complimentaryUntil: any(named: 'complimentaryUntil'),
    ),
  );

  Future<void> pump(
    WidgetTester tester, {
    InvitationTarget target = _scope,
    Size size = expandedWindow,
    ThemeData? theme,
    double? textScale,
    List<String>? initialEmails,
  }) async {
    await pumpApp(
      tester,
      size: size,
      theme: theme,
      textScale: textScale,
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
            path: '/scopes/:scopeId/invitations',
            builder: (context, state) => InvitationsScreen(
              target: ScopeTarget(state.pathParameters['scopeId']!),
            ),
          ),
          GoRoute(
            path: '/system-settings/invitations',
            builder: (context, state) => InvitationsScreen(
              target: const HeimdallTarget(),
              initialEmails: initialEmails,
            ),
          ),
        ],
      ),
    );
  }

  final addressesField = find.widgetWithText(TextFormField, 'Email addresses');
  final hoursField = find.widgetWithText(TextFormField, 'Hours');
  final sendButton = find.widgetWithText(FilledButton, 'Send invitations');
  final validityField = find.byType(
    DropdownButtonFormField<InvitationValidity>,
  );

  Future<void> enterAddresses(WidgetTester tester, String text) async {
    await tester.ensureVisible(addressesField);
    await tester.enterText(addressesField, text);
    await tester.pump();
  }

  Future<void> chooseValidity(WidgetTester tester, String label) async {
    await tester.ensureVisible(validityField);
    await tester.pumpAndSettle();
    await tester.tap(validityField);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapSend(WidgetTester tester) async {
    await tester.ensureVisible(sendButton);
    await tester.pumpAndSettle();
    await tester.tap(sendButton);
    await tester.pumpAndSettle();
  }

  bool sendEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(sendButton).onPressed != null;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = _MockRegistrationInvitationRepository();
    scopes = _MockScopeRepository();
    settings = _MockSystemSettingsRepository();
    store = InMemoryTokenStore();
    when(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer(
      (_) async => Success<envelope.Page<RegistrationInvitation>>(
        _page(const <RegistrationInvitation>[]),
      ),
    );
    scopeModeIs(RegistrationMode.inviteOnly);
    heimdallModeIs(RegistrationMode.inviteOnly);
  });

  testWidgets(
    'GivenMixedSeparators_WhenSent_ThenThreeAddressesGoWithSevenDays',
    (tester) async {
      // Given
      answerSendWith(
        const Success<List<InvitationSendResult>>(<InvitationSendResult>[]),
      );
      await pump(tester);
      await enterAddresses(tester, 'a@x.io, b@x.io\n\n c@x.io;');

      // When
      await tapSend(tester);

      // Then
      verify(
        () => repository.send(
          _scope,
          emails: <String>['a@x.io', 'b@x.io', 'c@x.io'],
          lifetime: const Duration(seconds: 604800),
        ),
      ).called(1);
    },
  );

  testWidgets('GivenFiftyOneAddresses_WhenSent_ThenRefusedWithoutARequest', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await enterAddresses(
      tester,
      <String>[for (var i = 0; i < 51; i++) 'p$i@example.com'].join(', '),
    );

    // When
    await tapSend(tester);

    // Then
    expect(find.text('Up to 50 addresses at a time.'), findsOneWidget);
    verifyNothingSent();
  });

  testWidgets(
    'GivenFiftyOneAddressesOfWhichTwoRepeat_WhenSent_ThenFiftyAreSent',
    (tester) async {
      // Given
      answerSendWith(
        const Success<List<InvitationSendResult>>(<InvitationSendResult>[]),
      );
      await pump(tester);
      await enterAddresses(
        tester,
        <String>[
          for (var i = 0; i < 50; i++) 'p$i@example.com',
          'P0@EXAMPLE.COM',
        ].join('\n'),
      );

      // When
      await tapSend(tester);

      // Then
      final emails =
          verify(
                () => repository.send(
                  _scope,
                  emails: captureAny(named: 'emails'),
                  lifetime: any(named: 'lifetime'),
                ),
              ).captured.single
              as List<String>;
      expect(emails, hasLength(50));
      expect(find.text('Up to 50 addresses at a time.'), findsNothing);
    },
  );

  testWidgets('GivenNoAddress_WhenSent_ThenOneIsAskedForWithoutARequest', (
    tester,
  ) async {
    // Given
    await pump(tester);
    await enterAddresses(tester, ' ,;\n ');

    // When
    await tapSend(tester);

    // Then
    expect(find.text('Enter at least one email address.'), findsOneWidget);
    verifyNothingSent();
  });

  testWidgets('GivenTheValidityChoice_WhenOpened_ThenSevenDaysIsChosen', (
    tester,
  ) async {
    // Given / When
    await pump(tester);

    // Then
    expect(
      find.descendant(of: validityField, matching: find.text('7 days')),
      findsOneWidget,
    );
    expect(hoursField, findsNothing);
  });

  testWidgets('GivenOneHourChosen_WhenSent_ThenTheLifetimeIsAnHour', (
    tester,
  ) async {
    // Given
    answerSendWith(
      const Success<List<InvitationSendResult>>(<InvitationSendResult>[]),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');
    await chooseValidity(tester, '1 hour');

    // When
    await tapSend(tester);

    // Then
    verify(
      () => repository.send(
        _scope,
        emails: <String>['ada@example.com'],
        lifetime: const Duration(seconds: 3600),
      ),
    ).called(1);
  });

  testWidgets('GivenACustomValidityOf36Hours_WhenSent_ThenItIsTheLifetime', (
    tester,
  ) async {
    // Given
    answerSendWith(
      const Success<List<InvitationSendResult>>(<InvitationSendResult>[]),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');
    await chooseValidity(tester, 'Custom');
    await tester.enterText(hoursField, '36');

    // When
    await tapSend(tester);

    // Then
    verify(
      () => repository.send(
        _scope,
        emails: <String>['ada@example.com'],
        lifetime: const Duration(hours: 36),
      ),
    ).called(1);
  });

  for (final hours in <String>['0', '721', '1.5']) {
    testWidgets(
      'GivenACustomValidityOf${hours}Hours_WhenSent_ThenRefusedWithoutARequest',
      (tester) async {
        // Given
        await pump(tester);
        await enterAddresses(tester, 'ada@example.com');
        await chooseValidity(tester, 'Custom');
        await tester.enterText(hoursField, hours);

        // When
        await tapSend(tester);

        // Then
        expect(find.text('Between 1 and 720 hours.'), findsOneWidget);
        verifyNothingSent();
      },
    );
  }

  testWidgets(
    'GivenEachOutcome_WhenSent_ThenOneRowPerAddressWithItsLabelAndTheSentExpiry',
    (tester) async {
      // Given
      answerSendWith(
        Success<List<InvitationSendResult>>(<InvitationSendResult>[
          _sentToAda,
          ..._results,
        ]),
      );
      await pump(tester);
      await enterAddresses(
        tester,
        'ada@example.com, grace@example.com, alan@example.com, not-an-address',
      );

      // When
      await tapSend(tester);

      // Then
      final context = tester.element(find.byType(SendInvitationsForm));
      for (final (email, label) in <(String, String)>[
        ('ada@example.com', 'Sent'),
        ('grace@example.com', 'Already registered'),
        ('alan@example.com', 'Sent recently — try again in a few minutes'),
        ('not-an-address', 'Not a valid address'),
      ]) {
        expect(find.text(email), findsOneWidget, reason: email);
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(
        find.text(
          'Expires ${formatDateTime(context, DateTime.utc(2026, 12, 9, 9))}',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Expires '), findsOneWidget);
      // AF-42g — what was not sent stays, to be corrected and sent again;
      // what was sent goes, so a second tap does not send it again.
      expect(
        tester.widget<TextFormField>(addressesField).controller!.text,
        'grace@example.com\nalan@example.com\nnot-an-address',
      );
      // Outcomes are not errors.
      expect(find.byType(ErrorBanner), findsNothing);
    },
  );

  testWidgets('GivenAtLeastOneSent_WhenSent_ThenTheListReloads', (
    tester,
  ) async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester);
    when(
      () => repository.list(
        any(),
        status: any(named: 'status'),
        pageNumber: any(named: 'pageNumber'),
        pageSize: any(named: 'pageSize'),
      ),
    ).thenAnswer(
      (_) async => Success<envelope.Page<RegistrationInvitation>>(
        _page(<RegistrationInvitation>[
          RegistrationInvitation(
            id: 'i9',
            email: 'listed@example.com',
            status: InvitationStatus.pending,
            createdAt: DateTime.utc(2026, 12, 2, 9),
            expiresAt: DateTime.utc(2026, 12, 9, 9),
          ),
        ]),
      ),
    );
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    verify(() => repository.list(_scope, pageNumber: 1)).called(2);
    expect(find.text('listed@example.com'), findsOneWidget);
  });

  testWidgets('GivenNoneSent_WhenSent_ThenTheListIsNotReadAgain', (
    tester,
  ) async {
    // Given
    answerSendWith(const Success<List<InvitationSendResult>>(_results));
    await pump(tester);
    await enterAddresses(tester, 'grace@example.com');

    // When
    await tapSend(tester);

    // Then
    verify(() => repository.list(_scope, pageNumber: 1)).called(1);
  });

  testWidgets('GivenASendInFlight_WhenTappedAgain_ThenOneRequestIsSent', (
    tester,
  ) async {
    // Given
    final answer = Completer<Result<List<InvitationSendResult>>>();
    when(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
        kind: any(named: 'kind'),
        complimentaryPlan: any(named: 'complimentaryPlan'),
        complimentaryUntil: any(named: 'complimentaryUntil'),
      ),
    ).thenAnswer((_) => answer.future);
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');
    await tester.ensureVisible(sendButton);
    await tester.pumpAndSettle();
    await tester.tap(sendButton);
    await tester.pump();

    // When
    await tester.tap(sendButton, warnIfMissed: false);
    await tester.pump();

    // Then
    expect(sendEnabled(tester), isFalse);
    answer.complete(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await tester.pumpAndSettle();
    verify(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
        kind: any(named: 'kind'),
        complimentaryPlan: any(named: 'complimentaryPlan'),
        complimentaryUntil: any(named: 'complimentaryUntil'),
      ),
    ).called(1);
    expect(sendEnabled(tester), isTrue);
  });

  testWidgets('GivenAConflict_WhenSent_ThenTheApiMessageShows', (tester) async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(
        Failure(
          kind: FailureKind.conflict,
          errors: <String>["Registration here doesn't accept invitations."],
        ),
      ),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');
    // The mode changed meanwhile, which the re-read finds.
    scopeModeIs(RegistrationMode.closed);

    // When
    await tapSend(tester);

    // Then
    expect(
      find.text("Registration here doesn't accept invitations."),
      findsOneWidget,
    );
    expect(find.text('Sent'), findsNothing);
    expect(find.text(_scopeClosed), findsOneWidget);
    expect(sendEnabled(tester), isFalse);
  });

  testWidgets('GivenARateLimit_WhenSent_ThenTheMessageAndItsHintShow', (
    tester,
  ) async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(
        Failure(
          kind: FailureKind.rateLimited,
          errors: <String>['Too many requests.'],
          retryAfter: Duration(seconds: 30),
        ),
      ),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(find.text('Too many requests.'), findsOneWidget);
    expect(find.text('Try again in 30 seconds.'), findsOneWidget);
    expect(find.text('Sent'), findsNothing);
    // FR-UX-09 — held for the wait the API asked for, then offered again.
    expect(sendEnabled(tester), isFalse);
    await tester.tap(sendButton, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 29));
    expect(sendEnabled(tester), isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(sendEnabled(tester), isTrue);
    expect(find.text('Try again in 30 seconds.'), findsOneWidget);
    verify(
      () => repository.send(
        any(),
        emails: any(named: 'emails'),
        lifetime: any(named: 'lifetime'),
        kind: any(named: 'kind'),
        complimentaryPlan: any(named: 'complimentaryPlan'),
        complimentaryUntil: any(named: 'complimentaryUntil'),
      ),
    ).called(1);
  });

  testWidgets('GivenARateLimitWithoutAWait_WhenSent_ThenSendIsNotHeld', (
    tester,
  ) async {
    // Given
    answerSendWith(
      const FailureResult<List<InvitationSendResult>>(
        Failure(
          kind: FailureKind.rateLimited,
          errors: <String>['Too many requests.'],
        ),
      ),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(find.text('Too many requests.'), findsOneWidget);
    expect(sendEnabled(tester), isTrue);
  });

  for (final (name, mode) in <(String, RegistrationMode)>[
    ('Closed', RegistrationMode.closed),
    ('OpenWithoutInvites', RegistrationMode.openWithoutInvites),
  ]) {
    testWidgets(
      'GivenAScope${name}_WhenOpened_ThenTheFormIsDisabledAndSaysWhy',
      (tester) async {
        // Given
        scopeModeIs(mode);

        // When
        await pump(tester);

        // Then
        expect(find.text(_scopeClosed), findsOneWidget);
        expect(find.text(_heimdallClosed), findsNothing);
        expect(tester.widget<TextFormField>(addressesField).enabled, isFalse);
        expect(sendEnabled(tester), isFalse);
        // AF-42d — the list still shows.
        expect(find.text('No invitations sent yet.'), findsOneWidget);
      },
    );
  }

  for (final (name, mode) in <(String, RegistrationMode)>[
    ('InviteOnly', RegistrationMode.inviteOnly),
    ('OpenWithInvites', RegistrationMode.openWithInvites),
  ]) {
    testWidgets('GivenAScope${name}_WhenOpened_ThenTheFormIsEnabled', (
      tester,
    ) async {
      // Given
      scopeModeIs(mode);

      // When
      await pump(tester);

      // Then
      expect(find.text(_scopeClosed), findsNothing);
      expect(tester.widget<TextFormField>(addressesField).enabled, isTrue);
      expect(sendEnabled(tester), isTrue);
    });
  }

  testWidgets(
    'GivenHeimdallClosed_WhenOpened_ThenTheFormIsDisabledAndSaysWhy',
    (tester) async {
      // Given
      heimdallModeIs(RegistrationMode.closed);

      // When
      await pump(tester, target: const HeimdallTarget());

      // Then
      expect(find.text(_heimdallClosed), findsOneWidget);
      expect(find.text(_scopeClosed), findsNothing);
      expect(sendEnabled(tester), isFalse);
      verifyNever(
        () =>
            scopes.getById(any(), includeDeleted: any(named: 'includeDeleted')),
      );
    },
  );

  testWidgets('GivenHeimdallInviteOnly_WhenSent_ThenHeimdallIsTheTarget', (
    tester,
  ) async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester, target: const HeimdallTarget());
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(find.text(_heimdallClosed), findsNothing);
    verify(
      () => repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
        kind: InvitationKind.customer,
      ),
    ).called(1);
  });

  testWidgets('GivenTheModeStillBeingRead_WhenOpened_ThenNothingCanBeSent', (
    tester,
  ) async {
    // Given
    final mode = Completer<Result<Scope>>();
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer((_) => mode.future);

    // When
    await pump(tester);

    // Then
    expect(sendEnabled(tester), isFalse);
    expect(find.text(_scopeClosed), findsNothing);
    mode.complete(
      const Success<Scope>(
        Scope(
          id: 's1',
          name: 'Acme',
          description: '',
          registrationMode: RegistrationMode.inviteOnly,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(sendEnabled(tester), isTrue);
  });

  for (final (name, size) in <(String, Size)>[
    ('Compact', compactWindow),
    ('Medium', mediumWindow),
    ('Expanded', expandedWindow),
  ]) {
    testWidgets(
      'GivenA${name}WindowAndFiftyResults_WhenSent_ThenNothingOverflows',
      (tester) async {
        // Given
        const email =
            'a.very.long.address.for.an.invited.person@subdomain.example.com';
        final emails = <String>[
          email,
          for (var i = 1; i < maxInvitationAddresses; i++) 'p$i@example.com',
        ];
        answerSendWith(
          Success<List<InvitationSendResult>>(<InvitationSendResult>[
            for (final address in emails)
              InvitationSendResult(
                email: address,
                outcome: InvitationSendOutcome.coolingDown,
              ),
          ]),
        );
        await pump(tester, size: size);
        await enterAddresses(tester, emails.join('\n'));

        // When
        await tapSend(tester);

        // Then
        expect(find.text(email), findsOneWidget);
        expect(find.text('No invitations sent yet.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('GivenTheDarkTheme_WhenSent_ThenTheResultsShow', (tester) async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester, theme: buildDarkTheme());
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(find.text('Sent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GivenAScopeClosedOnACompactWindow_WhenOpened_ThenItFits', (
    tester,
  ) async {
    // Given
    scopeModeIs(RegistrationMode.closed);

    // When
    await pump(tester, size: compactWindow, theme: buildDarkTheme());

    // Then
    expect(find.text(_scopeClosed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'GivenSomeSentAndSomeNot_WhenSent_ThenOnlyTheUnsentStayInTheField',
    (tester) async {
      // Given
      answerSendWith(
        Success<List<InvitationSendResult>>(<InvitationSendResult>[
          const InvitationSendResult(
            email: 'grace@example.com',
            outcome: InvitationSendOutcome.coolingDown,
          ),
          // The API may answer an address in its own case.
          InvitationSendResult(
            email: 'ada@example.com',
            outcome: InvitationSendOutcome.sent,
            expiresAt: DateTime.utc(2026, 12, 9, 9),
          ),
        ]),
      );
      await pump(tester);
      await enterAddresses(tester, 'grace@example.com; Ada@Example.com');

      // When
      await tapSend(tester);

      // Then
      expect(
        tester.widget<TextFormField>(addressesField).controller!.text,
        'grace@example.com',
      );
      expect(
        find.text('Sent recently — try again in a few minutes'),
        findsOneWidget,
      );
      expect(find.text('Sent'), findsOneWidget);
    },
  );

  testWidgets('GivenEverySent_WhenSent_ThenTheFieldIsEmptiedAndResultsStay', (
    tester,
  ) async {
    // Given
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester);
    await enterAddresses(tester, 'ada@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(tester.widget<TextFormField>(addressesField).controller!.text, '');
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(find.text('Sent'), findsOneWidget);
  });

  testWidgets('GivenNoneSent_WhenSent_ThenTheFieldIsKeptAsTyped', (
    tester,
  ) async {
    // Given
    answerSendWith(const Success<List<InvitationSendResult>>(_results));
    await pump(tester);
    await enterAddresses(tester, 'grace@example.com, alan@example.com');

    // When
    await tapSend(tester);

    // Then
    expect(
      tester.widget<TextFormField>(addressesField).controller!.text,
      'grace@example.com, alan@example.com',
    );
  });

  testWidgets('GivenAGoneScope_WhenOpened_ThenTheFormIsDisabledWithoutText', (
    tester,
  ) async {
    // Given
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => const FailureResult<Scope>(
        Failure(kind: FailureKind.notFound, errors: <String>['Not found.']),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(sendEnabled(tester), isFalse);
    expect(find.text(_scopeClosed), findsNothing);
  });

  testWidgets('GivenAForbiddenScope_WhenOpened_ThenTheFormIsDisabled', (
    tester,
  ) async {
    // Given
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => const FailureResult<Scope>(
        Failure(kind: FailureKind.forbidden, errors: <String>['Forbidden.']),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(sendEnabled(tester), isFalse);
    expect(find.text(_scopeClosed), findsNothing);
  });

  testWidgets('GivenTheScopeUnreachable_WhenOpened_ThenTheFormIsLeftToTheApi', (
    tester,
  ) async {
    // Given
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => const FailureResult<Scope>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(sendEnabled(tester), isTrue);
  });

  testWidgets(
    'GivenHeimdallsModeUnreachable_WhenOpened_ThenTheFormIsLeftToTheApi',
    (tester) async {
      // Given
      when(() => settings.registrationMode()).thenAnswer(
        (_) async => const FailureResult<RegistrationMode>(
          Failure(kind: FailureKind.network, errors: <String>[]),
        ),
      );

      // When
      await pump(tester, target: const HeimdallTarget());

      // Then
      expect(sendEnabled(tester), isTrue);
    },
  );

  testWidgets('GivenHeimdallsModeRefused_WhenOpened_ThenTheFormIsDisabled', (
    tester,
  ) async {
    // Given
    when(() => settings.registrationMode()).thenAnswer(
      (_) async => const FailureResult<RegistrationMode>(
        Failure(kind: FailureKind.forbidden, errors: <String>['Forbidden.']),
      ),
    );

    // When
    await pump(tester, target: const HeimdallTarget());

    // Then
    expect(sendEnabled(tester), isFalse);
    expect(find.text(_heimdallClosed), findsNothing);
  });

  // A mode read refused for a reason the list does not explain (a 429, a
  // validation failure) disables the form, and says why.
  testWidgets(
    'GivenTheScopeReadRateLimited_WhenOpened_ThenTheFormIsDisabledWithTheReason',
    (tester) async {
      // Given
      when(
        () =>
            scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
      ).thenAnswer(
        (_) async => const FailureResult<Scope>(
          Failure(
            kind: FailureKind.rateLimited,
            errors: <String>['Too many requests. Try again shortly.'],
          ),
        ),
      );

      // When
      await pump(tester);

      // Then
      expect(sendEnabled(tester), isFalse);
      expect(
        find.descendant(
          of: find.byType(SendInvitationsForm),
          matching: find.byType(ErrorBanner),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Too many requests. Try again shortly.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenHeimdallsModeReadInvalid_WhenOpened_ThenTheFormIsDisabledWithTheReason',
    (tester) async {
      // Given
      when(() => settings.registrationMode()).thenAnswer(
        (_) async => const FailureResult<RegistrationMode>(
          Failure(
            kind: FailureKind.validation,
            errors: <String>['The request is not valid.'],
          ),
        ),
      );

      // When
      await pump(tester, target: const HeimdallTarget());

      // Then
      expect(sendEnabled(tester), isFalse);
      expect(
        find.descendant(
          of: find.byType(SendInvitationsForm),
          matching: find.text('The request is not valid.'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('GivenAForbiddenScope_WhenOpened_ThenTheFormShowsNoBanner', (
    tester,
  ) async {
    // Given — the list below explains a refusal; the form need not repeat it.
    when(
      () => scopes.getById('s1', includeDeleted: any(named: 'includeDeleted')),
    ).thenAnswer(
      (_) async => const FailureResult<Scope>(
        Failure(kind: FailureKind.forbidden, errors: <String>['Forbidden.']),
      ),
    );

    // When
    await pump(tester);

    // Then
    expect(
      find.descendant(
        of: find.byType(SendInvitationsForm),
        matching: find.byType(ErrorBanner),
      ),
      findsNothing,
    );
  });

  final pendingAda = RegistrationInvitation(
    id: 'i1',
    email: 'pending.person@example.com',
    status: InvitationStatus.pending,
    createdAt: DateTime.utc(2026, 12, 1, 9),
    expiresAt: DateTime.utc(2026, 12, 8, 9),
    invitedByName: 'Grace Hopper',
  );

  void listTwoPages() =>
      when(
        () => repository.list(
          any(),
          status: any(named: 'status'),
          pageNumber: any(named: 'pageNumber'),
          pageSize: any(named: 'pageSize'),
        ),
      ).thenAnswer(
        (_) async => Success<envelope.Page<RegistrationInvitation>>(
          envelope.Page<RegistrationInvitation>(
            items: <RegistrationInvitation>[pendingAda],
            pageNumber: 1,
            pageSize: 20,
            totalItems: 21,
            totalPages: 2,
          ),
        ),
      );

  for (final (name, size) in <(String, Size)>[
    ('Compact', compactWindow),
    ('Medium', mediumWindow),
    ('Expanded', expandedWindow),
  ]) {
    for (final listed in <bool>[false, true]) {
      testWidgets('GivenDoubledTextOnA${name}Window${listed ? 'AndAList' : ''}_'
          'WhenCustomIsChosen_ThenNothingOverflows', (tester) async {
        // Given
        if (listed) {
          listTwoPages();
        }
        await pump(tester, size: size, textScale: 2.0);
        expect(tester.takeException(), isNull);

        // When
        await chooseValidity(tester, 'Custom');

        // Then
        expect(hoursField, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'GivenDoubledTextAndAClosedScopeOnACompactWindow_WhenOpened_ThenNothingOverflows',
    (tester) async {
      // Given
      scopeModeIs(RegistrationMode.closed);
      listTwoPages();

      // When
      await pump(tester, size: compactWindow, textScale: 2.0);

      // Then
      expect(find.text(_scopeClosed), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (name, size, keyboard) in <(String, Size, double)>[
    ('APhone', const Size(360, 640), 280),
    ('AShortDesktop', const Size(800, 400), 200),
    ('ACompact', compactWindow, 340),
  ]) {
    for (final listed in <bool>[false, true]) {
      testWidgets(
        'Given${name}WindowWithTheKeyboardUp${listed ? 'AndAList' : ''}_'
        'WhenTyping_ThenNothingOverflows',
        (tester) async {
          // Given
          if (listed) {
            listTwoPages();
          }
          await pump(tester, size: size);

          // When
          await tester.showKeyboard(addressesField);
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          await tester.enterText(addressesField, 'ada@example.com');
          await tester.pumpAndSettle();

          // Then
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'GivenDoubledTextAndAKeyboardOnACompactWindow_WhenSent_ThenNothingOverflows',
    (tester) async {
      // Given
      answerSendWith(const Success<List<InvitationSendResult>>(_results));
      listTwoPages();
      await pump(tester, size: compactWindow, textScale: 1.3);
      await tester.showKeyboard(addressesField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await enterAddresses(tester, 'grace@example.com');

      // When
      await tapSend(tester);

      // Then
      expect(tester.takeException(), isNull);
    },
  );

  // FR-RI-25: a Heimdall invitation always says what it registers; a
  // customer is the common case, so it is chosen first.
  testWidgets(
    'GivenAHeimdallTarget_WhenSendingWithDefaults_ThenKindIsCustomer',
    (tester) async {
      // Given
      heimdallModeIs(RegistrationMode.inviteOnly);
      answerSendWith(
        Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
      );
      await pump(tester, target: const HeimdallTarget());
      await enterAddresses(tester, 'ada@example.com');

      // When
      await tapSend(tester);

      // Then
      expect(find.byKey(const Key('sendInvitations.kind')), findsOneWidget);
      verify(
        () => repository.send(
          const HeimdallTarget(),
          emails: <String>['ada@example.com'],
          lifetime: const Duration(days: 7),
          kind: InvitationKind.customer,
        ),
      ).called(1);
    },
  );

  testWidgets('GivenSystemAdminKind_ThenNoFreePlanIsOffered', (tester) async {
    // Given
    heimdallModeIs(RegistrationMode.inviteOnly);
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester, target: const HeimdallTarget());
    expect(find.byKey(const Key('sendInvitations.freePlan')), findsOneWidget);

    // When
    await tester.tap(find.byKey(const Key('sendInvitations.kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System Admin').last);
    await tester.pumpAndSettle();
    await enterAddresses(tester, 'ada@example.com');
    await tapSend(tester);

    // Then
    expect(find.byKey(const Key('sendInvitations.freePlan')), findsNothing);
    expect(find.text('Free until'), findsNothing);
    verify(
      () => repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
        kind: InvitationKind.systemAdmin,
      ),
    ).called(1);
  });

  testWidgets('GivenGrowthUntilADate_WhenSent_ThenTheGrantIsPassed', (
    tester,
  ) async {
    // Given
    heimdallModeIs(RegistrationMode.inviteOnly);
    answerSendWith(
      Success<List<InvitationSendResult>>(<InvitationSendResult>[_sentToAda]),
    );
    await pump(tester, target: const HeimdallTarget());
    await tester.tap(find.byKey(const Key('sendInvitations.freePlan')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Growth').last);
    await tester.pumpAndSettle();

    // When — the picker's suggested date is accepted
    await tester.tap(find.widgetWithText(OutlinedButton, 'Free until'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await enterAddresses(tester, 'ada@example.com');
    await tapSend(tester);

    // Then
    final captured = verify(
      () => repository.send(
        const HeimdallTarget(),
        emails: <String>['ada@example.com'],
        lifetime: const Duration(days: 7),
        kind: InvitationKind.customer,
        complimentaryPlan: 'growth',
        complimentaryUntil: captureAny(named: 'complimentaryUntil'),
      ),
    ).captured;
    final until = captured.single as DateTime;
    expect(until.isAfter(DateTime.now()), isTrue);
  });

  testWidgets('GivenAScopeTarget_ThenNoKindIsOffered', (tester) async {
    // Given
    scopeModeIs(RegistrationMode.inviteOnly);

    // When
    await pump(tester);

    // Then
    expect(find.byKey(const Key('sendInvitations.kind')), findsNothing);
    expect(find.byKey(const Key('sendInvitations.freePlan')), findsNothing);
  });

  testWidgets('GivenInitialEmails_WhenOpened_ThenTheAddressesAreFilled', (
    tester,
  ) async {
    // Given
    heimdallModeIs(RegistrationMode.inviteOnly);

    // When
    await pump(
      tester,
      target: const HeimdallTarget(),
      initialEmails: <String>['ada@example.com', 'grace@example.com'],
    );

    // Then
    expect(find.text('ada@example.com\ngrace@example.com'), findsOneWidget);
  });

  testWidgets(
    'GivenAFreePlanAndLargeText_WhenShownCompact_ThenNothingOverflows',
    (tester) async {
      // Given
      heimdallModeIs(RegistrationMode.inviteOnly);
      await pump(
        tester,
        target: const HeimdallTarget(),
        size: compactWindow,
        textScale: 2,
      );

      // When
      await tester.ensureVisible(
        find.byKey(const Key('sendInvitations.freePlan')),
      );
      await tester.tap(find.byKey(const Key('sendInvitations.freePlan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scale').last);
      await tester.pumpAndSettle();

      // Then
      expect(find.widgetWithText(OutlinedButton, 'Free until'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
