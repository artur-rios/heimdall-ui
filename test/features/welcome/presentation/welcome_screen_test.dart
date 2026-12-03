import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/about/presentation/about_screen.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/presentation/waiting_list_form.dart';
import 'package:heimdall_ui/features/welcome/presentation/welcome_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../support/pump_app.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

void main() {
  const accepted =
      'Thanks. If the address is new, a confirmation email is on its way.';

  late _MockWaitingListRepository repository;
  late List<Uri> opened;

  setUp(() {
    repository = _MockWaitingListRepository();
    opened = <Uri>[];
  });

  Future<bool> openLink(
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    opened.add(uri);
    return true;
  }

  Future<void> pump(WidgetTester tester, {Size size = expandedWindow}) =>
      pumpApp(
        tester,
        size: size,
        overrides: [
          waitingListRepositoryProvider.overrideWithValue(repository),
        ],
        routerFor: (_) => GoRouter(
          initialLocation: '/welcome',
          routes: <RouteBase>[
            GoRoute(
              path: '/welcome',
              builder: (c, s) => WelcomeScreen(openLink: openLink),
            ),
            for (final path in <String>[
              '/login',
              '/about',
              '/privacy',
              '/terms',
              '/refunds',
            ])
              GoRoute(path: path, builder: (c, s) => Text('page $path')),
          ],
        ),
      );

  Finder field() => find.byKey(WaitingListForm.emailFieldKey);
  Finder submit() => find.byKey(WaitingListForm.submitKey);

  Future<void> scrollTo(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

  group('content', () {
    testWidgets('GivenTheSections_WhenOpened_ThenTheyShowInOrder', (
      tester,
    ) async {
      // When
      await pump(tester);

      // Then — what it is, the projects, the pricing, the notice, the form
      final tops = <double>[
        for (final text in <String>[
          WelcomeScreen.whatItIsHeading,
          WelcomeScreen.projectsHeading,
          WelcomeScreen.pricingHeading,
          WelcomeScreen.inviteOnlyNotice,
        ])
          tester.getTopLeft(find.text(text)).dy,
        tester.getTopLeft(field()).dy,
      ];
      expect(tops, List<double>.of(tops)..sort());
    });

    testWidgets('GivenTheNotice_WhenOpened_ThenItIsTheSpecsWords', (
      tester,
    ) async {
      // When
      await pump(tester);

      // Then
      expect(
        find.text(
          "Heimdall is invite-only for now. Leave your email and you'll hear "
          "from us when there's a place.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('GivenThePlans_WhenOpened_ThenEachShowsItsLimitsAndPrices', (
      tester,
    ) async {
      // When
      await pump(tester);

      // Then
      for (final text in <String>[
        'Starter',
        '1 scope',
        '1,000 users',
        r'$9 / month',
        r'$90 / year',
        'Growth',
        '5 scopes',
        '10,000 users',
        r'$29 / month',
        r'$290 / year',
        'Scale',
        '20 scopes',
        '50,000 users',
        r'$79 / month',
        r'$790 / year',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(pricingPlans.map((p) => p.name), <String>[
        'Starter',
        'Growth',
        'Scale',
      ]);
    });

    testWidgets('GivenTheProjectsAndContact_WhenTapped_ThenTheirLinksOpen', (
      tester,
    ) async {
      // Given
      await pump(tester);

      // When
      for (final label in <String>[
        'heimdall-api',
        'heimdall-ui',
        'Documentation site',
        'Larger needs: contact us',
      ]) {
        await scrollTo(tester, find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }

      // Then
      expect(opened, <Uri>[
        heimdallApiRepositoryUrl,
        heimdallUiRepositoryUrl,
        documentationUrl,
        largerNeedsContact,
      ]);
      expect(largerNeedsContact.scheme, 'mailto');
    });

    for (final (label, path) in <(String, String)>[
      ('Sign in', '/login'),
      ('About', '/about'),
      ('Privacy notice', '/privacy'),
      ('Terms of service', '/terms'),
      ('Refund policy', '/refunds'),
    ]) {
      testWidgets(
        'GivenTheFooter_WhenTapping${label.replaceAll(' ', '')}_ThenItOpens',
        (tester) async {
          // Given
          await pump(tester);
          final link = find.widgetWithText(TextButton, label).last;
          await scrollTo(tester, link);

          // When
          await tester.tap(link);
          await tester.pumpAndSettle();

          // Then
          expect(find.text('page $path'), findsOneWidget);
        },
      );
    }

    testWidgets('GivenACompactWindow_WhenOpened_ThenNothingOverflows', (
      tester,
    ) async {
      // When
      await pump(tester, size: compactWindow);

      // Then
      expect(tester.takeException(), isNull);
      expect(field(), findsOneWidget);
    });
  });

  group('the form', () {
    testWidgets(
      'GivenAnInvalidAddress_WhenSubmitted_ThenRefusedBeforeSending',
      (tester) async {
        // Given
        await pump(tester);
        await scrollTo(tester, submit());
        await tester.enterText(field(), 'not-an-address');

        // When
        await tester.tap(submit());
        await tester.pump();

        // Then
        expect(find.text('Enter a valid email address.'), findsOneWidget);
        verifyNever(() => repository.join(any()));
      },
    );

    testWidgets(
      'GivenSuccess_WhenSubmitted_ThenTheMessageShowsAndTheFieldClears',
      (tester) async {
        // Given
        when(() => repository.join(any()))
            .thenAnswer((_) async => const Success<String>(accepted));
        await pump(tester);
        await scrollTo(tester, submit());
        await tester.enterText(field(), 'ada@example.com');

        // When
        await tester.tap(submit());
        await tester.pumpAndSettle();

        // Then
        expect(find.text(accepted), findsOneWidget);
        expect(
          tester
              .widget<TextField>(
                find.descendant(of: field(), matching: find.byType(TextField)),
              )
              .controller!
              .text,
          isEmpty,
        );
      },
    );

    testWidgets(
      'GivenAFailure_WhenSubmitted_ThenTheErrorShowsAndTheAddressStays',
      (tester) async {
        // Given
        when(() => repository.join(any())).thenAnswer(
          (_) async => const FailureResult<String>(
            Failure(kind: FailureKind.network, errors: <String>[]),
          ),
        );
        await pump(tester);
        await scrollTo(tester, submit());
        await tester.enterText(field(), 'ada@example.com');

        // When
        await tester.tap(submit());
        await tester.pumpAndSettle();

        // Then
        expect(find.text(kUnreachableMessage), findsOneWidget);
        expect(find.text('ada@example.com'), findsOneWidget);
      },
    );

    testWidgets('GivenASendInFlight_WhenShown_ThenTheButtonIsDisabled', (
      tester,
    ) async {
      // Given
      final answer = Completer<Result<String>>();
      when(() => repository.join(any())).thenAnswer((_) => answer.future);
      await pump(tester);
      await scrollTo(tester, submit());
      await tester.enterText(field(), 'ada@example.com');

      // When
      await tester.tap(submit());
      await tester.pump();

      // Then
      expect(tester.widget<FilledButton>(submit()).onPressed, isNull);
      answer.complete(const Success<String>(accepted));
      await tester.pumpAndSettle();
    });

    testWidgets(
      'GivenTheConsentLine_WhenItsLinkIsTapped_ThenThePrivacyNoticeOpens',
      (tester) async {
        // Given
        await pump(tester);
        final link = find.byKey(WaitingListForm.privacyLinkKey);
        await scrollTo(tester, link);

        // When
        await tester.tap(link);
        await tester.pumpAndSettle();

        // Then
        expect(find.text('page /privacy'), findsOneWidget);
      },
    );
  });
}
