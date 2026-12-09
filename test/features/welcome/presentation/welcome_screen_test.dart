import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:heimdall_ui/app/theme.dart';
import 'package:heimdall_ui/core/result/result.dart';
import 'package:heimdall_ui/features/about/presentation/about_screen.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart';
import 'package:heimdall_ui/features/plans/domain/plan_repository.dart';
import 'package:heimdall_ui/features/waiting_list/domain/waiting_list_repository.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart';
import 'package:heimdall_ui/features/welcome/presentation/waiting_list_form.dart';
import 'package:heimdall_ui/features/welcome/presentation/welcome_screen.dart';
import 'package:heimdall_ui/features/welcome/presentation/welcome_sections.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../support/pump_app.dart';

class _MockWaitingListRepository extends Mock
    implements WaitingListRepository {}

class _MockPlanRepository extends Mock implements PlanRepository {}

void main() {
  const accepted =
      'Thanks. If the address is new, a confirmation email is on its way.';

  late _MockWaitingListRepository repository;
  late _MockPlanRepository plans;
  late List<Uri> opened;
  late List<String?> windows;

  setUp(() {
    repository = _MockWaitingListRepository();
    plans = _MockPlanRepository();
    when(() => plans.list()).thenAnswer(
      (_) async => const FailureResult<List<Plan>>(
        Failure(kind: FailureKind.network, errors: <String>[]),
      ),
    );
    opened = <Uri>[];
    windows = <String?>[];
  });

  Future<bool> openLink(
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
    String? webOnlyWindowName,
  }) async {
    opened.add(uri);
    windows.add(webOnlyWindowName);
    return true;
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = expandedWindow,
    Uri? publicPages,
  }) => pumpApp(
    tester,
    size: size,
    overrides: [
      waitingListRepositoryProvider.overrideWithValue(repository),
      planRepositoryProvider.overrideWithValue(plans),
    ],
    routerFor: (_) => GoRouter(
      initialLocation: '/welcome',
      routes: <RouteBase>[
        GoRoute(
          path: '/welcome',
          builder: (c, s) =>
              WelcomeScreen(openLink: openLink, publicPages: publicPages),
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

      // Then — the hero, what it does, how, the plans, the notice, the form
      final tops = <double>[
        for (final text in <String>[
          WelcomeScreen.headline,
          WelcomeScreen.featuresHeading,
          WelcomeScreen.howItWorksHeading,
          WelcomeScreen.pricingHeading,
          WelcomeScreen.inviteOnlyNotice,
        ])
          tester.getTopLeft(find.text(text)).dy,
        tester.getTopLeft(field()).dy,
      ];
      expect(tops, List<double>.of(tops)..sort());
    });

    testWidgets('GivenTheProductCopy_WhenOpened_ThenThePageShowsEveryLine', (
      tester,
    ) async {
      // When — the static home page is written from the same constants, so
      // what this page says and what that one says cannot drift apart
      await pump(tester);

      // Then
      for (final text in <String>[
        productHeadline,
        productSummary,
        inviteOnlyBadge,
        featuresHeading,
        featuresSummary,
        for (final feature in productFeatures) ...<String>[
          feature.title,
          feature.body,
        ],
        howItWorksHeading,
        howItWorksSummary,
        for (final step in howItWorksSteps) ...<String>[step.title, step.body],
        plansHeading,
        inviteOnlyNotice,
        productLine,
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text(joinWaitingListLabel), findsWidgets);
      expect(find.text(readDocumentationLabel), findsOneWidget);
    });

    testWidgets(
      'GivenTheLinksAndLabels_WhenOpened_ThenThePageShowsTheHomePagesWords',
      (tester) async {
        // When — the static home page takes these from product.dart and
        // plans.dart; this page's widgets spell them out
        await pump(tester, publicPages: Uri.parse('https://example.com/'));

        // Then — the top bar, the plans, the waiting list and the footer
        for (final text in <String>[
          plansLinkLabel,
          documentationLinkLabel,
          signInLabel,
          monthlyPricesLabel,
          yearlyPricesLabel,
          popularPlanBadge,
          largerNeedsQuestion(
            scopes: pricingPlans.last.scopes,
            users: pricingPlans.last.users,
          ),
          contactUsLabel,
          waitingListHeading,
          footerProductTitle.toUpperCase(),
          pricingLinkLabel,
          footerLegalTitle.toUpperCase(),
          termsAndPoliciesLinkLabel,
          privacyNoticeLinkLabel,
          termsOfServiceLinkLabel,
          refundPolicyLinkLabel,
          footerAccountTitle.toUpperCase(),
          aboutLinkLabel,
        ]) {
          expect(find.text(text), findsWidgets, reason: text);
        }
      },
    );

    testWidgets('GivenTheHeroAndPlans_WhenOpened_ThenTheirIconsAreTheHomes', (
      tester,
    ) async {
      // When — the static home page draws these as SVG
      // (tool/src/material_icons.dart)
      await pump(tester);

      // Then
      for (final icon in <IconData>[
        Icons.mark_email_unread_outlined,
        Icons.menu_book_outlined,
        Icons.check_circle,
        ...WelcomeFeatures.icons,
      ]) {
        expect(find.byIcon(icon), findsWidgets, reason: '$icon');
      }
    });

    test('GivenTheFeatures_WhenRead_ThenEachHasItsOwnIcon', () {
      // Then — the icons are matched to the features by position
      expect(WelcomeFeatures.icons, hasLength(productFeatures.length));
      expect(WelcomeFeatures.icons.toSet(), hasLength(productFeatures.length));
    });

    test('GivenTheDocumentationAddress_WhenParsed_ThenItIsTheAboutScreens', () {
      // Then
      expect(Uri.parse(documentationAddress), documentationUrl);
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

    testWidgets('GivenThePage_WhenOpened_ThenNoRepositoryIsNamedOrLinked', (
      tester,
    ) async {
      // When
      await pump(tester);

      // Then — the documentation is the one outside link
      expect(find.textContaining('heimdall-api'), findsNothing);
      expect(find.textContaining('heimdall-ui'), findsNothing);
      expect(find.textContaining('GitHub'), findsNothing);
    });

    const apiPlans = <Plan>[
      Plan(
        code: 'starter',
        name: 'Starter',
        maxScopes: 2,
        maxUsers: 2500,
        monthly: Price(amount: 1000, currencyCode: 'USD'),
        yearly: Price(amount: 10000, currencyCode: 'USD'),
      ),
      Plan(
        code: 'growth',
        name: 'Growth',
        maxScopes: 6,
        maxUsers: 12000,
        monthly: Price(amount: 3049, currencyCode: 'USD'),
        yearly: Price(amount: 30000, currencyCode: 'USD'),
      ),
      Plan(
        code: 'scale',
        name: 'Scale',
        maxScopes: 25,
        maxUsers: 60000,
        monthly: Price(amount: 8000, currencyCode: 'USD'),
        yearly: Price(amount: 80000, currencyCode: 'USD'),
      ),
    ];

    Finder inCard(String name, String text) => find.descendant(
      of: find.byKey(WelcomeScreen.planCardKey(name)),
      matching: find.text(text),
    );

    void answerWith(List<Plan> list) =>
        when(() => plans.list())
            .thenAnswer((_) async => Success<List<Plan>>(list));

    testWidgets('GivenApiPrices_WhenShown_ThenTheyAreTheApis', (tester) async {
      // Given
      answerWith(apiPlans);

      // When
      await pump(tester);

      // Then
      expect(inCard('Starter', r'$10'), findsOneWidget);
      expect(inCard('Growth', r'$30.49'), findsOneWidget);
      expect(inCard('Scale', r'$80'), findsOneWidget);
      expect(inCard('Starter', '/ month'), findsOneWidget);
      expect(find.text('Price shown at checkout'), findsNothing);
    });

    testWidgets('GivenApiLimits_WhenShown_ThenTheyAreTheApis', (tester) async {
      // Given
      answerWith(apiPlans);

      // When
      await pump(tester);

      // Then
      expect(inCard('Starter', '2 scopes'), findsOneWidget);
      expect(
        inCard('Starter', '2,500 users across your scopes'),
        findsOneWidget,
      );
      expect(inCard('Scale', '25 scopes'), findsOneWidget);
      expect(
        inCard('Scale', '60,000 users across your scopes'),
        findsOneWidget,
      );
      expect(inCard('Growth', 'Every Heimdall feature'), findsOneWidget);
    });

    testWidgets(
      'GivenTheCallFails_WhenShown_ThenConstantsLimitsAndPriceShownAtCheckout',
      (tester) async {
        // When
        await pump(tester);

        // Then
        for (final plan in pricingPlans) {
          expect(
            inCard(plan.name, 'Price shown at checkout'),
            findsOneWidget,
            reason: plan.name,
          );
          expect(
            inCard(
              plan.name,
              plan.scopes == 1 ? '1 scope' : '${plan.scopes} scopes',
            ),
            findsOneWidget,
          );
          expect(
            inCard(
              plan.name,
              '${groupThousands(plan.users)} users across your scopes',
            ),
            findsOneWidget,
          );
        }
        expect(pricingPlans.map((p) => p.name), <String>[
          'Starter',
          'Growth',
          'Scale',
        ]);
      },
    );

    testWidgets('GivenAPlanWithoutAPrice_WhenShown_ThenPriceShownAtCheckout', (
      tester,
    ) async {
      // Given
      answerWith(<Plan>[
        apiPlans[0],
        const Plan(
          code: 'growth',
          name: 'Growth',
          maxScopes: 6,
          maxUsers: 12000,
        ),
      ]);

      // When
      await pump(tester);

      // Then
      expect(inCard('Starter', r'$10'), findsOneWidget);
      expect(inCard('Growth', 'Price shown at checkout'), findsOneWidget);
      expect(inCard('Growth', '6 scopes'), findsOneWidget);
    });

    testWidgets('GivenAYearlyToggle_WhenShown_ThenYearlyPrices', (
      tester,
    ) async {
      // Given
      answerWith(apiPlans);
      await pump(tester);
      final yearly = find.text('Yearly · 2 months free');
      await scrollTo(tester, yearly);

      // When
      await tester.tap(yearly);
      await tester.pumpAndSettle();

      // Then
      expect(inCard('Starter', r'$100'), findsOneWidget);
      expect(inCard('Growth', r'$300'), findsOneWidget);
      expect(inCard('Scale', r'$800'), findsOneWidget);
      expect(inCard('Starter', '/ year'), findsOneWidget);
      expect(inCard('Starter', r'$10'), findsNothing);
    });

    testWidgets('GivenGrowth_WhenOpened_ThenItAloneIsMarkedMostPopular', (
      tester,
    ) async {
      // When
      await pump(tester);

      // Then
      expect(find.text('Most popular'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(WelcomeScreen.planCardKey('Growth')),
          matching: find.text('Most popular'),
        ),
        findsOneWidget,
      );
    });

    for (final (name, key) in <(String, Key)>[
      ('Hero', WelcomeScreen.heroJoinKey),
      ('Starter', WelcomeScreen.planJoinKey('Starter')),
      ('Scale', WelcomeScreen.planJoinKey('Scale')),
    ]) {
      testWidgets('Given${name}sJoin_WhenTapped_ThenTheFormComesIntoView', (
        tester,
      ) async {
        // Given
        await pump(tester);
        await scrollTo(tester, find.byKey(key));

        // When
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();

        // Then — the form's field is inside the window
        final window = tester.view.physicalSize / tester.view.devicePixelRatio;
        final top = tester.getTopLeft(field()).dy;
        expect(top, greaterThanOrEqualTo(0));
        expect(top, lessThan(window.height));
      });
    }

    testWidgets(
      'GivenTheDocumentationAndContactLinks_WhenTapped_ThenTheyOpen',
      (tester) async {
        // Given
        await pump(tester);

        // When
        for (final target in <Finder>[
          find.byKey(WelcomeScreen.heroDocsKey),
          find.byKey(WelcomeScreen.navDocsKey),
          find.text('Contact us'),
        ]) {
          await scrollTo(tester, target);
          await tester.tap(target);
          await tester.pump();
        }

        // Then
        expect(opened, <Uri>[
          documentationUrl,
          documentationUrl,
          largerNeedsContact,
        ]);
        expect(largerNeedsContact.scheme, 'mailto');
      },
    );

    testWidgets('GivenTheTopBar_WhenSignInIsTapped_ThenSignInOpens', (
      tester,
    ) async {
      // Given
      await pump(tester);

      // When
      await tester.tap(find.byKey(WelcomeScreen.navSignInKey));
      await tester.pumpAndSettle();

      // Then
      expect(find.text('page /login'), findsOneWidget);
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
          final link = find.descendant(
            of: find.byKey(WelcomeScreen.footerKey),
            matching: find.text(label),
          );
          await scrollTo(tester, link);

          // When
          await tester.tap(link);
          await tester.pumpAndSettle();

          // Then
          expect(find.text('page $path'), findsOneWidget);
        },
      );
    }

    for (final (label, path) in <(String, String)>[
      ('Pricing', '/pricing'),
      ('Terms and policies', '/legal'),
    ]) {
      testWidgets('GivenTheWebBuild_WhenTapping${label.replaceAll(' ', '')}_'
          'ThenItsPageLoadsInPlace', (tester) async {
        // Given — the static page beside the app, not one of its routes
        await pump(
          tester,
          publicPages: Uri.parse('https://heimdall.example/welcome'),
        );
        final link = find.descendant(
          of: find.byKey(WelcomeScreen.footerKey),
          matching: find.text(label),
        );
        await scrollTo(tester, link);

        // When
        await tester.tap(link);
        await tester.pump();

        // Then
        expect(opened, <Uri>[Uri.parse('https://heimdall.example$path')]);
        expect(windows, <String?>['_self']);
      });
    }

    testWidgets(
      'GivenAnotherPlatform_WhenTheFooterShows_ThenItLeavesOutTheWebPages',
      (tester) async {
        // Given
        await pump(tester);
        await scrollTo(tester, find.byKey(WelcomeScreen.footerKey));

        // Then — there is no server beside the app to serve them
        for (final label in <String>['Pricing', 'Terms and policies']) {
          expect(
            find.descendant(
              of: find.byKey(WelcomeScreen.footerKey),
              matching: find.text(label),
            ),
            findsNothing,
          );
        }
      },
    );

    testWidgets('GivenTheFooter_WhenDocumentationIsTapped_ThenTheDocsOpen', (
      tester,
    ) async {
      // Given
      await pump(tester);
      final link = find.descendant(
        of: find.byKey(WelcomeScreen.footerKey),
        matching: find.text('Documentation'),
      );
      await scrollTo(tester, link);

      // When
      await tester.tap(link);
      await tester.pump();

      // Then
      expect(opened, <Uri>[documentationUrl]);
    });

    for (final (name, size) in <(String, Size)>[
      ('Compact', compactWindow),
      ('Medium', mediumWindow),
      ('Expanded', expandedWindow),
    ]) {
      testWidgets(
        'GivenA${name}Window_WhenScrolledThrough_ThenNothingOverflows',
        (tester) async {
          // When — the web build's footer, with its links to the static pages
          await pump(
            tester,
            size: size,
            publicPages: Uri.parse('https://heimdall.example/welcome'),
          );
          await scrollTo(tester, find.byKey(WelcomeScreen.footerKey));

          // Then
          expect(tester.takeException(), isNull);
          expect(field(), findsOneWidget);
        },
      );
    }

    testWidgets(
      'GivenTheDarkThemeAndLargeText_WhenScrolledThrough_ThenNothingOverflows',
      (tester) async {
        // When
        await pumpApp(
          tester,
          size: compactWindow,
          theme: buildDarkTheme(),
          textScale: 1.5,
          overrides: [
            waitingListRepositoryProvider.overrideWithValue(repository),
          ],
          home: WelcomeScreen(openLink: openLink),
        );
        await scrollTo(tester, find.byKey(WelcomeScreen.footerKey));

        // Then
        expect(tester.takeException(), isNull);
      },
    );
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
