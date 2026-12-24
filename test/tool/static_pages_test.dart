import 'dart:convert';
import 'dart:io';

import 'package:bifrost_ui/static.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/core/storage/token_store.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../../tool/src/material_icons.dart';
import '../../tool/src/static_pages.dart';

void main() {
  const terms = '''
# Terms

*Version 1.0*

## 1. Who

Offered by **Artur Rios** & co: <https://www.example.com/legal/x>.

- one
- two
''';

  const refunds = '''
# Refunds

Ask within 14 days.
''';

  const privacy = '''
---
title: "Privacy Notice"
weight: 47
---

# Privacy

See the [Data Protection Document](Data%20Protection%20Document.md) and the
[ANPD](https://www.gov.br/anpd/).

| | |
| --- | --- |
| **Controller** | Artur Rios |
''';

  Map<String, String> build({
    String apiBaseUrl = 'https://api.example.com',
    List<PricingPlan> plans = pricingPlans,
    int year = 2031,
  }) => buildStaticPages(
    termsOfService: terms,
    refundPolicy: refunds,
    privacyNotice: privacy,
    apiBaseUrl: apiBaseUrl,
    plans: plans,
    year: year,
  );

  // A price's slot as the pages write it: empty, for the price script to fill
  // with the API's prices; the pages hold no price of their own (FR-CA-18).
  String priceSlot(String slot) => '<span data-price="$slot"></span>';

  const titles = <String, String>{
    'home.html': 'Heimdall — Identity and sign-in for your apps',
    'pricing.html': 'Pricing — Heimdall',
    'legal.html': 'Terms and policies — Heimdall',
    'about.html': 'About — Heimdall',
    'terms.html': 'Terms of service — Heimdall',
    'privacy.html': 'Privacy notice — Heimdall',
    'refunds.html': 'Refund policy — Heimdall',
  };

  const paths = <String, String>{
    'home.html': '/',
    'pricing.html': '/pricing',
    'legal.html': '/legal',
    'about.html': '/about',
    'terms.html': '/terms',
    'privacy.html': '/privacy',
    'refunds.html': '/refunds',
  };

  String escaped(String text) =>
      const HtmlEscape(HtmlEscapeMode.element).convert(text);

  group('every page', () {
    test('GivenTheSources_WhenBuilt_ThenThereIsOneFilePerPage', () {
      // When
      final pages = build();

      // Then
      expect(pages.keys.toSet(), titles.keys.toSet());
    });

    for (final MapEntry(key: file, value: title) in titles.entries) {
      test('Given${paths[file]}_WhenBuilt_ThenItIsAStandaloneEnglishPage', () {
        // When
        final page = build()[file]!;

        // Then
        expect(page, startsWith('<!DOCTYPE html>\n<html lang="en">'));
        expect(page, contains('<meta charset="utf-8">'));
        expect(
          page,
          contains(
            '<meta name="viewport" '
            'content="width=device-width, initial-scale=1">',
          ),
        );
        expect(page, contains('<title>$title</title>'));
        expect(
          RegExp(r'<meta name="description" content="[^"]{20,}">')
              .hasMatch(page),
          isTrue,
        );
        expect(page, contains('<style>'));
        expect(page, contains('<main id="content"'));
        expect(page, contains('</html>\n'));
      });

      test('Given${paths[file]}_WhenBuilt_ThenItsHeaderLinksTheHomePage', () {
        // When
        final page = build()[file]!;
        final header = RegExp('<header[^>]*>([\\s\\S]*?)</header>')
            .firstMatch(page)!
            .group(1)!;

        // Then — the name, after the mark, which is a picture of it
        expect(
          RegExp(
            r'<a class="brand" href="/"><svg [^>]*aria-hidden="true"[^>]*>'
            r'[\s\S]*?</svg><span>Heimdall</span></a>',
          ).hasMatch(header),
          isTrue,
          reason: header,
        );
      });

      test('Given${paths[file]}_WhenBuilt_ThenItsTopBarIsTheWelcomePages', () {
        // When
        final page = build()[file]!;
        final header = RegExp('<header[^>]*>([\\s\\S]*?)</header>')
            .firstMatch(page)!
            .group(1)!;
        // the home page's own sections, or the home page's from elsewhere
        final home = file == 'home.html' ? '' : '/';

        // Then — Plans, the documentation, Sign in and the waiting list
        expect(header, contains('<nav aria-label="Heimdall">'));
        expect(header, contains('href="$home#plans">$plansLinkLabel</a>'));
        expect(
          header,
          contains('href="$documentationAddress">$documentationLinkLabel</a>'),
        );
        expect(header, contains('href="/login">$signInLabel</a>'));
        expect(
          header,
          contains('href="$home#get-started">$requestAccessLabel</a>'),
        );
      });

      test(
        'Given${paths[file]}_WhenBuilt_ThenItsFooterHasTheWelcomeColumns',
        () {
          // When
          final page = build()[file]!;
          final footer = RegExp('<footer[^>]*>([\\s\\S]*?)</footer>')
              .firstMatch(page)!
              .group(1)!;
          final home = file == 'home.html' ? '' : '/';
          String link(String href, String label) {
            final current = href == paths[file] ? ' aria-current="page"' : '';

            return '<a href="$href"$current>$label</a>';
          }

          // Then — the welcome page's columns, in its order, with the static
          // pages in place of the app's screens
          final columns = <String, List<String>>{
            footerProductTitle: <String>[
              link('$home#plans', plansLinkLabel),
              link('/pricing', pricingLinkLabel),
              link(documentationAddress, documentationLinkLabel),
            ],
            footerLegalTitle: <String>[
              link('/legal', termsAndPoliciesLinkLabel),
              link('/privacy', privacyNoticeLinkLabel),
              link('/terms', termsOfServiceLinkLabel),
              link('/refunds', refundPolicyLinkLabel),
            ],
            footerAccountTitle: <String>[
              link('/login', signInLabel),
              link('/about', aboutLinkLabel),
            ],
          };
          var from = 0;
          for (final MapEntry(key: title, value: links) in columns.entries) {
            final at = footer.indexOf('>$title</h2>', from);
            expect(at, greaterThan(from), reason: title);
            from = at;
            for (final anchor in links) {
              final next = footer.indexOf(anchor, from);
              expect(next, greaterThan(from), reason: anchor);
              from = next;
            }
          }
          expect(footer, contains(escaped(productLine)));
          expect(footer, contains('© 2031 Heimdall'));
        },
      );

      test('Given${paths[file]}_WhenBuilt_ThenItsFooterLinksEveryPage', () {
        // When
        final page = build()[file]!;
        final footer = RegExp('<footer[^>]*>([\\s\\S]*?)</footer>')
            .firstMatch(page)!
            .group(1)!;

        // Then — each pricing and policy page once, the page itself marked
        // as the current one; the home page is the header's, not the footer's
        for (final path in paths.values.where((path) => path != '/')) {
          final current = path == paths[file];
          expect(
            footer,
            contains(
              current
                  ? '<a href="$path" aria-current="page">'
                  : '<a href="$path">',
            ),
          );
        }
        expect(footer, contains('Artur Rios'));
        expect(footer, contains('Moneta'));
      });

      test('Given${paths[file]}_WhenBuilt_ThenItLoadsNothingFromElsewhere', () {
        // When
        final page = build()[file]!;

        // Then — no inline script, and no script, stylesheet or font from
        // another origin: the Content-Security-Policy allows only 'self'
        final scripts = RegExp('<script[^>]*>').allMatches(page);
        for (final script in scripts) {
          expect(script.group(0), matches(RegExp(r'src="/[^/]')));
        }
        expect(page, isNot(contains('<link rel="stylesheet"')));
        expect(page, isNot(contains('@import')));
        for (final url in RegExp(r'url\(([^)]*)\)').allMatches(page)) {
          expect(url.group(1), matches(RegExp('^/[^/]')), reason: url.group(0));
        }
      });

      test('Given${paths[file]}_WhenBuilt_ThenItsFontIsBifrostsGeist', () {
        // When
        final page = build()[file]!;

        // Then — the Geist the Flutter build bundles for the app, from this
        // origin, with the system's fonts behind it (bifrostCss's stack)
        for (final face in geistFaces.entries) {
          expect(
            page,
            contains(
              '@font-face{font-family:"Geist";'
              'src:url(/$geistFontFolder/${face.value}) format("truetype");'
              'font-weight:${face.key};font-display:swap}',
            ),
          );
        }
        expect(page, contains('font:var(--bf-type-body-weight)'));
        expect(page, contains('var(--bf-font-sans)'));
      });

      test(
        'Given${paths[file]}_WhenBuilt_ThenItsColoursAreBifrostsVariables',
        () {
          // When
          final page = build()[file]!;

          // Then — the design system's CSS and Heimdall's accent, in the
          // page's own stylesheet, and none of the old palette
          expect(page, contains(bifrostCss));
          expect(page, contains(bifrostAccentCss['heimdall']!));
          for (final old in <String>[
            '#38608f',
            '#a2c9fe',
            '#d2e4ff',
            '#1c4875',
          ]) {
            expect(page.toLowerCase(), isNot(contains(old)));
          }
          for (final name in <String>{
            ...RegExp(r'var\((--bf-[a-z0-9-]+)')
                .allMatches(page)
                .map((match) => match.group(1)!),
          }) {
            expect(
              page,
              contains('$name:'),
              reason:
                  '$name is used but the design system has no such variable',
            );
          }
        },
      );

      test('Given${paths[file]}_WhenBuilt_ThenItFollowsTheSystemScheme', () {
        // When
        final page = build()[file]!;

        // Then — Bifrost's dark values apply when the system asks for dark;
        // the page has no switch of its own
        expect(page, contains('prefers-color-scheme: dark'));
        expect(page, contains('color-scheme:light dark'));
      });
    }

    test('GivenTheImage_WhenBuilt_ThenItBundlesTheGeistThePagesLoad', () {
      // Given — the Geist faces ship in bifrost_ui's assets, whichever way
      // the build treats Flutter's own web resources
      final dockerfile = File('Dockerfile').readAsStringSync();
      final faces = geistFaces.values.map(
        (file) => RegExp(r'^Geist-(.+)\.ttf$').firstMatch(file)!.group(1)!,
      );

      // Then — the build fails if a Flutter release moves one the pages load
      expect(
        dockerfile,
        contains('flutter build web --release --no-web-resources-cdn'),
      );
      expect(dockerfile, contains('for face in ${faces.join(' ')}; do'));
      expect(
        dockerfile,
        contains('test -f "build/web/$geistFontFolder/Geist-\$face.ttf"'),
      );
    });

    test('GivenTheToolsImports_WhenRead_ThenTheImageBuildContextHasThem', () {
      // Given — .dockerignore leaves out tool/ but for the files it names
      final ignore = File('.dockerignore').readAsLinesSync();
      final files = <String>{};
      final pending = <String>['tool/build_static_pages.dart'];
      while (pending.isNotEmpty) {
        final file = pending.removeLast();
        if (!files.add(file)) {
          continue;
        }
        final folder = File(file).parent.path;
        for (final match in RegExp(
          r"^import '([^:']+)';",
          multiLine: true,
        ).allMatches(File(file).readAsStringSync())) {
          pending.add(
            Uri.file('$folder/').resolve(match.group(1)!).toFilePath(),
          );
        }
      }

      // Then — each file the tool runs from is let back in
      expect(ignore, contains('tool/*'));
      for (final file in files) {
        expect(ignore, contains('!$file'), reason: file);
      }
    });

    test('GivenThePages_WhenBuilt_ThenEachIsDistinct', () {
      // When
      final pages = build();

      // Then
      expect(pages.values.toSet(), hasLength(pages.length));
    });
  });

  group('the legal texts', () {
    test('GivenMarkdown_WhenBuilt_ThenThePageCarriesItAsHtml', () {
      // When
      final page = build()['terms.html']!;

      // Then
      expect(page, contains('<h1>Terms</h1>'));
      expect(page, contains('<em>Version 1.0</em>'));
      expect(page, contains('<h2>1. Who</h2>'));
      expect(page, contains('<strong>Artur Rios</strong> &amp; co'));
      expect(
        page,
        contains(
          '<a href="https://www.example.com/legal/x">'
          'https://www.example.com/legal/x</a>',
        ),
      );
      expect(page, contains('<li>one</li>'));
    });

    test('GivenTheRefundPolicy_WhenBuilt_ThenItsPageCarriesIt', () {
      // When
      final page = build()['refunds.html']!;

      // Then
      expect(page, contains('<h1>Refunds</h1>'));
      expect(page, contains('<p>Ask within 14 days.</p>'));
    });

    test('GivenThePrivacyNotice_WhenBuilt_ThenItsFrontMatterIsLeftOut', () {
      // When
      final page = build()['privacy.html']!;

      // Then
      expect(page, contains('<h1>Privacy</h1>'));
      expect(page, isNot(contains('weight: 47')));
    });

    test('GivenThePrivacyNotice_WhenBuilt_ThenItsLinksResolveAsInTheApp', () {
      // When
      final page = build()['privacy.html']!;

      // Then
      expect(
        page,
        contains(
          '<a href="https://github.com/artur-rios/heimdall-api/blob/main/'
          'docs/requirements/Data%20Protection%20Document.md">',
        ),
      );
      expect(page, contains('<a href="https://www.gov.br/anpd/">'));
    });

    test('GivenATable_WhenBuilt_ThenItIsAnHtmlTable', () {
      // When
      final page = build()['privacy.html']!;

      // Then
      expect(page, contains('<table>'));
      expect(page, contains('<td><strong>Controller</strong></td>'));
    });

    test('GivenTheLegalIndex_WhenBuilt_ThenItLinksEachText', () {
      // When
      final page = build()['legal.html']!;
      final main = RegExp('<main[^>]*>([\\s\\S]*?)</main>')
          .firstMatch(page)!
          .group(1)!;

      // Then
      expect(main, contains('<h1>Terms and policies</h1>'));
      for (final path in <String>[
        '/terms',
        '/privacy',
        '/refunds',
        '/pricing',
      ]) {
        expect(main, contains('<a href="$path">'));
      }
    });
  });

  group('the bundled texts', () {
    String asset(String path) => File(path).readAsStringSync();

    final pages = buildStaticPages(
      termsOfService: asset('assets/legal/terms_of_service.md'),
      refundPolicy: asset('assets/legal/refund_policy.md'),
      privacyNotice: asset('assets/privacy/privacy_notice.md'),
      apiBaseUrl: 'https://api.example.com',
    );

    for (final (file, source) in <(String, String)>[
      ('terms.html', 'assets/legal/terms_of_service.md'),
      ('refunds.html', 'assets/legal/refund_policy.md'),
      ('privacy.html', 'assets/privacy/privacy_notice.md'),
    ]) {
      test('Given${file}_WhenBuilt_ThenEveryHeadingOfItsSourceIsOnIt', () {
        // Given
        final headings = RegExp(
          r'^#{1,6} (.+)$',
          multiLine: true,
        ).allMatches(asset(source)).map((match) => match.group(1)!).toList();

        // Then
        expect(headings, isNotEmpty);
        for (final heading in headings) {
          expect(pages[file], contains(_escape(heading)));
        }
      });
    }

    test('GivenTheHomePagesSeller_WhenBuilt_ThenTheTermsSayTheSame', () {
      // Given — what the home page restates from the terms, as plain text
      String text(String html) => html
          .replaceAll(RegExp('<[^>]*>'), '')
          .replaceAll(RegExp(r'\s+'), ' ');
      final terms = text(asset('assets/legal/terms_of_service.md'));
      final home = text(pages['home.html']!);

      // Then
      for (final claim in <String>[
        'Heimdall is an identity service for applications, offered by '
            'Artur Rios',
        'We sell you the subscription and bill it through Moneta, our own '
            'billing system',
        'Stripe processes your card payment for us',
      ]) {
        expect(terms, contains(claim), reason: 'the terms: $claim');
      }
      for (final claim in <String>[
        'Heimdall is an identity service for applications, offered by '
            'Artur Rios',
        'We sell you the subscription and bill it through Moneta, our own '
            'billing system',
        'Stripe processes your card payment for us',
      ]) {
        expect(home, contains(claim), reason: 'the home page: $claim');
      }
    });

    test('GivenTheTerms_WhenBuilt_ThenTheyNameTheSellerAndMoneta', () {
      // Then
      expect(pages['terms.html'], contains('offered by Artur Rios'));
      expect(
        pages['terms.html'],
        contains('<strong>You buy your plan from us.</strong>'),
      );
      expect(pages['terms.html'], contains('Moneta, our own billing system'));
    });

    test('GivenTheRefundPolicy_WhenBuilt_ThenItGivesFourteenDays', () {
      // Then
      expect(
        pages['refunds.html'],
        contains('ask within 14 days of the first payment'),
      );
    });
  });

  group('the about page', () {
    String main(String page) =>
        RegExp('<main[^>]*>([\\s\\S]*?)</main>').firstMatch(page)!.group(1)!;

    test('GivenTheProduct_WhenBuilt_ThenItSaysWhatHeimdallIs', () {
      // When
      final page = main(build()['about.html']!);

      // Then — the product in the home page's words
      expect(page, contains('<h1>About Heimdall</h1>'));
      expect(page, contains(escaped(productHeadline)));
      expect(page, contains(escaped(productSummary)));
    });

    test('GivenTheSeller_WhenBuilt_ThenItNamesThemAndTheBillingSystem', () {
      // When
      final page = main(build()['about.html']!);

      // Then — who sells Heimdall, as the home page says, and how to reach them
      expect(page, contains('offered by Artur Rios'));
      expect(page, contains('Moneta, our own billing system'));
      expect(page, contains('href="mailto:$contactEmail"'));
    });

    test('GivenTheAboutScreen_WhenBuilt_ThenItGivesTheSameLinks', () {
      // When
      final page = main(build()['about.html']!);

      // Then — the author, the documentation and support, as the app's About
      // screen links them, and the pricing and legal pages
      for (final href in <String>[
        authorAddress,
        documentationAddress,
        supportAddress,
        '/pricing',
        '/legal',
      ]) {
        expect(page, contains('href="$href"'), reason: href);
      }
    });
  });

  group('the pricing page', () {
    String main(String page) =>
        RegExp('<main[^>]*>([\\s\\S]*?)</main>').firstMatch(page)!.group(1)!;

    test('GivenThePlans_WhenBuilt_ThenEachShowsItsNameTaglineAndLimits', () {
      // When
      final page = main(build()['pricing.html']!);

      // Then
      expect(page, contains('<h1>Pricing</h1>'));
      for (final plan in pricingPlans) {
        expect(page, contains('data-plan="${plan.code}"'));
        expect(page, contains('<h2>${plan.name}</h2>'));
        expect(page, contains(plan.tagline));
      }
      expect(page, contains('<li>1 scope</li>'));
      expect(page, contains('<li>5 scopes</li>'));
      expect(page, contains('<li>20 scopes</li>'));
      expect(page, contains('<li>1,000 users across your scopes</li>'));
      expect(page, contains('<li>10,000 users across your scopes</li>'));
      expect(page, contains('<li>50,000 users across your scopes</li>'));
      expect(
        '<li>Every Heimdall feature</li>'.allMatches(page),
        hasLength(pricingPlans.length),
      );
      expect('Most popular'.allMatches(page), hasLength(1));
    });

    test('GivenStaticPricingPage_WhenRendered_ThenNoFixedPriceInHtml', () {
      for (final file in <String>['pricing.html', 'home.html']) {
        // When
        final page = main(build()[file]!);

        // Then — an empty slot per plan and cycle, which the script fills
        // from the API; no price of the page's own, so none can drift from
        // what Moneta charges
        for (final plan in pricingPlans) {
          expect(
            page,
            contains(priceSlot('${plan.code}.monthly')),
            reason: file,
          );
          expect(
            page,
            contains(priceSlot('${plan.code}.yearly')),
            reason: file,
          );
        }
        for (final fixed in <String>[r'$9', r'$29', r'$79', r'US$', r'R$']) {
          expect(page, isNot(contains(fixed)), reason: '$file: $fixed');
        }
        expect(page, isNot(contains(priceShownAtCheckout)), reason: file);
        // the currency note waits, hidden, for the script's first price
        expect(
          page,
          contains(
            'data-price-note hidden>'
            'You pay in BRL or USD, depending on your billing country.</p>',
          ),
          reason: file,
        );
      }
      // several currencies take a smaller size than one on the home page
      expect(
        build()['home.html']!,
        contains('.plan-price .amount.multi{font-size:'),
      );
    });

    test('GivenTheLargestPlan_WhenBuilt_ThenLargerNeedsHaveAContact', () {
      // When
      final page = main(build()['pricing.html']!);

      // Then
      expect(page, contains('Need more than 20 scopes or 50,000 users?'));
      expect(
        page,
        contains('href="mailto:arturdev@duck.com?subject=Heimdall%20plans"'),
      );
    });

    test('GivenAnApiBaseUrl_WhenBuilt_ThenThePageCarriesIt', () {
      // When
      final page = build(
        apiBaseUrl: 'https://api.example.com/heimdall/',
      )['pricing.html']!;

      // Then — without its trailing slash, as the app's AppConfig has it
      expect(
        page,
        contains('data-api-base-url="https://api.example.com/heimdall"'),
      );
    });

    test('GivenThePricingPage_WhenBuilt_ThenItLoadsThePriceScript', () {
      // When
      final page = build()['pricing.html']!;

      // Then
      expect(page, contains('<script src="/$pricingScriptPath" defer>'));
    });

    for (final url in <String>[
      '',
      'api.example.com',
      'ftp://api.example.com',
      'https://',
      'https://api.example.com/?a=1',
      'https://api.example.com/#x',
    ]) {
      test('GivenTheApiBaseUrl"$url"_WhenBuilt_ThenItIsRefused', () {
        // Then
        expect(() => build(apiBaseUrl: url), throwsArgumentError);
      });
    }

    test('GivenTextWithMarkup_WhenBuilt_ThenItIsEscaped', () {
      // When
      final page = build(
        plans: const <PricingPlan>[
          PricingPlan(
            code: 'a"b',
            name: 'A & B',
            tagline: '<i>new</i>',
            scopes: 2,
            users: 3,
          ),
        ],
      )['pricing.html']!;

      // Then
      expect(page, contains('data-plan="a&quot;b"'));
      expect(page, contains('<h2>A &amp; B</h2>'));
      expect(page, contains('&lt;i&gt;new&lt;/i&gt;'));
    });

    test('GivenThePriceScript_WhenRead_ThenItUsesThePagesNames', () {
      // Given
      final script = File('tool/$pricingScriptSource').readAsStringSync();

      // Then — the attribute, the endpoint and the price slots it fills
      expect(script, contains('dataset.apiBaseUrl'));
      expect(script, contains("'/api/plans'"));
      expect(script, contains('[data-price="'));
      // the API's field names, the note it reveals, the class for several
      // currencies, and text written only as text
      expect(script, contains('plan.monthlyPrices'));
      expect(script, contains('plan.yearlyPrices'));
      expect(script, contains('[data-price-note]'));
      expect(script, contains("classList.add('multi')"));
      expect(script, contains('textContent'));
      expect(script, isNot(contains('innerHTML')));
    });
  });

  group('the home page', () {
    String main(String page) =>
        RegExp('<main[^>]*>([\\s\\S]*?)</main>').firstMatch(page)!.group(1)!;

    test('GivenTheProductCopy_WhenBuilt_ThenThePageSaysWhatHeimdallIs', () {
      // When
      final page = main(build()['home.html']!);

      // Then — the product's own words, from the shared constants
      expect(
        page,
        contains('<h1 id="top-heading">${escaped(productHeadline)}</h1>'),
      );
      for (final text in <String>[
        productSummary,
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
        pricingSummary,
        accessNotice,
      ]) {
        expect(page, contains(escaped(text)), reason: text);
      }
    });

    String section(String page, String id) =>
        RegExp('<section id="$id"[^>]*>([\\s\\S]*?)</section>')
            .firstMatch(page)!
            .group(1)!;

    test('GivenTheHomePage_WhenBuilt_ThenItsSectionsAreTheWelcomePages', () {
      // When
      final page = main(build()['home.html']!);

      // Then — the welcome page's bands in its order, then the seller
      final ids = RegExp('<section id="([^"]+)"')
          .allMatches(page)
          .map((match) => match.group(1))
          .toList();
      expect(ids, <String>[
        'top',
        'features',
        'how-it-works',
        'plans',
        'get-started',
        'seller',
      ]);
      for (final id in ids) {
        expect(page, contains('aria-labelledby="$id-heading"'), reason: id);
        expect(page, contains('id="$id-heading"'), reason: id);
      }
    });

    test('GivenTheHero_WhenBuilt_ThenItHasTheBadgeHeadlineButtonsAndArt', () {
      // When
      final hero = section(main(build()['home.html']!), 'top');

      // Then
      expect(
        hero,
        contains('<h1 id="top-heading">${escaped(productHeadline)}</h1>'),
      );
      expect(hero, contains(escaped(accessBadge)));
      expect(hero, contains('d="${markEmailUnreadOutlinedIcon.path}"'));
      expect(hero, contains(escaped(productSummary)));
      expect(hero, contains('href="#get-started">$requestAccessLabel</a>'));
      expect(hero, contains('href="$documentationAddress">'));
      expect(hero, contains('d="${menuBookOutlinedIcon.path}"'));
      expect(hero, contains('$readDocumentationLabel</a>'));
      expect(hero, contains('class="hero-art" aria-hidden="true"'));
    });

    test('GivenTheFeatures_WhenBuilt_ThenEachTileHasTheWelcomePagesIcon', () {
      // When
      final features = section(main(build()['home.html']!), 'features');
      final tiles = RegExp('<li class="tile">([\\s\\S]*?)</li>')
          .allMatches(features)
          .map((match) => match.group(1)!)
          .toList();

      // Then — a tile per feature, in order, each with its icon
      expect(tiles, hasLength(productFeatures.length));
      for (final (index, feature) in productFeatures.indexed) {
        expect(tiles[index], contains('<h3>${escaped(feature.title)}</h3>'));
        expect(tiles[index], contains(escaped(feature.body)));
        expect(tiles[index], contains('d="${featureIcons[index].path}"'));
      }
    });

    test('GivenEachIcon_WhenRead_ThenItIsTheMaterialIconOfItsName', () {
      // Then
      final icons = <MaterialIcon, IconData>{
        loginIcon: Icons.login,
        appsIcon: Icons.apps,
        keyOutlinedIcon: Icons.key_outlined,
        groupsOutlinedIcon: Icons.groups_outlined,
        verifiedUserOutlinedIcon: Icons.verified_user_outlined,
        historyIcon: Icons.history,
        markEmailUnreadOutlinedIcon: Icons.mark_email_unread_outlined,
        menuBookOutlinedIcon: Icons.menu_book_outlined,
        checkCircleIcon: Icons.check_circle,
      };
      for (final MapEntry(key: icon, value: data) in icons.entries) {
        expect(icon.codePoint, data.codePoint, reason: icon.name);
        expect(data.fontFamily, 'MaterialIcons', reason: icon.name);
        expect(icon.path, matches(RegExp(r'^M[0-9. MLHVCZ]+Z$')));
      }
    });

    test('GivenTheSteps_WhenBuilt_ThenTheyAreNumberedInOrder', () {
      // When
      final steps = section(main(build()['home.html']!), 'how-it-works');

      // Then
      for (final (index, step) in howItWorksSteps.indexed) {
        expect(
          steps,
          contains(
            '<span class="step-number" aria-hidden="true">${index + 1}</span>'
            '\n<h3>${escaped(step.title)}</h3>\n<p>${escaped(step.body)}</p>',
          ),
        );
      }
    });

    test('GivenThePlans_WhenBuilt_ThenEachHasACardLikeTheWelcomePages', () {
      // When
      final plans = section(main(build()['home.html']!), 'plans');

      // Then — name, tagline, both prices, the limits and the way in
      for (final plan in pricingPlans) {
        expect(plans, contains('data-plan="${plan.code}"'));
        expect(plans, contains('<h3>${escaped(plan.name)}</h3>'));
        expect(plans, contains(escaped(plan.tagline)));
        expect(plans, contains(priceSlot('${plan.code}.monthly')));
        expect(plans, contains(priceSlot('${plan.code}.yearly')));
        for (final feature in planFeatures(
          scopes: plan.scopes,
          users: plan.users,
        )) {
          expect(plans, contains('</svg>${escaped(feature)}</li>'));
        }
      }
      expect(popularPlanBadge.allMatches(plans), hasLength(1));
      expect(
        'href="#get-started">$requestAccessLabel</a>'.allMatches(plans),
        hasLength(pricingPlans.length),
      );
      expect(
        'd="${checkCircleIcon.path}"'.allMatches(plans),
        hasLength(pricingPlans.length * 3),
      );
    });

    test('GivenTheYear_WhenBuilt_ThenTheFooterGivesIt', () {
      // When — the year the image is built in, given here
      final page = build(year: 2040)['home.html']!;

      // Then
      expect(page, contains('© 2040 Heimdall'));
    });

    test('GivenABrowserWithoutHas_WhenStyled_ThenMonthlyPricesStillShow', () {
      // Given — a browser drops a whole selector list when it does not know
      // one of its selectors, so :has() must stand in rules of its own
      final page = build()['home.html']!;
      final css = RegExp('<style>([\\s\\S]*?)</style>')
          .firstMatch(page)!
          .group(1)!;
      final rules = RegExp(r'([^{}]+)\{([^{}]*)\}')
          .allMatches(css)
          .map((rule) => (selectors: rule.group(1)!, body: rule.group(2)!))
          .toList();

      // Then — the monthly prices are shown by a rule without :has()
      final monthly = rules.where(
        (rule) => rule.selectors
            .split(',')
            .any(
              (selector) =>
                  selector.trim() == '.plan-price[data-cycle=monthly]',
            ),
      );
      expect(monthly, isNotEmpty);
      for (final rule in monthly) {
        expect(rule.selectors, isNot(contains(':has(')));
        expect(rule.body, contains('display:block'));
      }
      // and every :has() selector stands only with others like it
      for (final rule in rules.where(
        (rule) => rule.selectors.contains(':has('),
      )) {
        for (final selector in rule.selectors.split(',')) {
          expect(selector, contains(':has('), reason: rule.selectors);
        }
      }
      // and the toggle shows only where it can work
      expect(css, contains('.cycle{display:none}'));
      expect(css, contains('@supports selector(:has(*)){.cycle{display:grid'));
    });

    test('GivenThePlans_WhenBuilt_ThenMonthlyAndYearlyCanBeChosen', () {
      // When
      final plans = section(main(build()['home.html']!), 'plans');

      // Then — one group, named by the plans' heading
      expect(
        plans,
        contains(
          '<div class="cycle" role="radiogroup" '
          'aria-labelledby="plans-heading">',
        ),
      );

      // Then — two radio buttons, monthly first and chosen, with no script
      expect(
        plans,
        contains(
          '<input type="radio" name="cycle" id="cycle-monthly" checked>'
          '<label for="cycle-monthly">$monthlyPricesLabel</label>',
        ),
      );
      expect(
        plans,
        contains(
          '<input type="radio" name="cycle" id="cycle-yearly">'
          '<label for="cycle-yearly">${escaped(yearlyPricesLabel)}</label>',
        ),
      );
    });

    test('GivenTheLargestPlan_WhenBuilt_ThenLargerNeedsHaveAContact', () {
      // When
      final plans = section(main(build()['home.html']!), 'plans');

      // Then
      expect(
        plans,
        contains(
          '${largerNeedsQuestion(scopes: 20, users: 50000)} '
          '<a href="mailto:$contactEmail?subject=Heimdall%20plans">'
          '$contactUsLabel</a>',
        ),
      );
    });

    test(
      'GivenTheHomePage_WhenBuilt_ThenItLoadsThePricesLikeThePricingPage',
      () {
        // When
        final page = build(
          apiBaseUrl: 'https://api.example.com/heimdall/',
        )['home.html']!;

        // Then — the pricing page's script, after the session script
        expect(
          page,
          contains(
            '<script src="/$homeScriptPath"></script>\n'
            '<script src="/$pricingScriptPath" defer></script>',
          ),
        );
        expect(
          page,
          contains('data-api-base-url="https://api.example.com/heimdall"'),
        );
      },
    );

    test('GivenTheWaitingList_WhenBuilt_ThenItHasTheForm', () {
      // When
      final page = main(build()['home.html']!);
      final waitingList = section(page, 'get-started');

      // Then — the notice, then the form: hidden until its script shows it,
      // since it can only be sent by that script
      expect(
        waitingList,
        contains('<h2 id="get-started-heading">$requestAccessHeading</h2>'),
      );
      expect(waitingList, contains(escaped(accessNotice)));
      expect(
        waitingList,
        contains(
          '<form id="$waitingListFormId" class="waiting-form" novalidate '
          'hidden>',
        ),
      );
      expect(
        waitingList,
        contains('<label for="waiting-list-email">Email</label>'),
      );
      expect(
        waitingList,
        contains(
          '<input id="waiting-list-email" name="email" type="email" '
          'autocomplete="email" required '
          'aria-describedby="waiting-list-privacy waiting-list-status">',
        ),
      );
      expect(
        waitingList,
        contains(
          '<p id="waiting-list-privacy" class="waiting-privacy">We use your '
          'address only to set up your access, and keep it as the '
          '<a href="/privacy">privacy notice</a> says.</p>',
        ),
      );
      expect(
        waitingList,
        contains(
          '<button type="submit" class="button filled">'
          '$requestAccessLabel</button>',
        ),
      );
      expect(
        waitingList,
        contains(
          '<p id="waiting-list-status" class="waiting-status" role="status" '
          'aria-live="polite"></p>',
        ),
      );
    });

    test('GivenAnEmptyStatus_WhenStyled_ThenItStaysForScreenReaders', () {
      // When
      final page = build()['home.html']!;

      // Then — a live region taken out of the page while empty is not
      // reliably announced when its text arrives: it only collapses
      expect(page, isNot(contains('.waiting-status:empty{display:none}')));
      expect(page, contains('.waiting-card .waiting-status:empty{margin:0}'));
    });

    test('GivenTheWaitingListScript_WhenRead_ThenItGivesFocusBack', () {
      // Given — the field and the button are disabled while sending, which
      // drops the focus they had
      final script = File('tool/$waitingListScriptSource').readAsStringSync();

      // Then
      expect(script, contains('document.activeElement'));
      expect(script, contains('focused.focus()'));
    });

    test('GivenNoJavaScript_WhenBuilt_ThenTheWaitingListSaysSo', () {
      // When
      final waitingList = section(main(build()['home.html']!), 'get-started');

      // Then — what to do instead of a form that cannot be sent
      expect(
        waitingList,
        contains(
          '<noscript><p class="waiting-note">Turn on JavaScript to send the '
          'form, or write to '
          '<a href="mailto:$contactEmail">$contactEmail</a> to request '
          'access.</p></noscript>',
        ),
      );
    });

    test('GivenTheHomePage_WhenBuilt_ThenItLoadsTheWaitingListScript', () {
      // When
      final pages = build();

      // Then — deferred, so the form exists when it runs; only on the home
      // page, the one with the form
      expect(
        pages['home.html'],
        contains('<script src="/$waitingListScriptPath" defer></script>'),
      );
      for (final MapEntry(key: file, value: page) in pages.entries) {
        if (file != 'home.html') {
          expect(page, isNot(contains(waitingListScriptPath)), reason: file);
        }
      }
    });

    test('GivenTheWaitingListScript_WhenRead_ThenItUsesThePagesNames', () {
      // Given
      final script = File('tool/$waitingListScriptSource').readAsStringSync();

      // Then — the form, its field and status, the API's root and endpoint
      expect(script, contains("getElementById('$waitingListFormId')"));
      expect(script, contains("getElementById('waiting-list-email')"));
      expect(script, contains("getElementById('waiting-list-status')"));
      expect(script, contains('dataset.apiBaseUrl'));
      expect(script, contains("'/api/waiting-list'"));
      expect(script, contains("method: 'POST'"));
      expect(script, contains('form.hidden = false'));
    });

    test('GivenTheWaitingListScript_WhenRead_ThenItWritesOnlyText', () {
      // Given — what it shows comes from the API
      final script = File('tool/$waitingListScriptSource').readAsStringSync();

      // Then
      expect(script, contains('textContent'));
      expect(script, isNot(contains('innerHTML')));
      expect(script, isNot(contains('insertAdjacentHTML')));
      expect(script, isNot(contains('document.write')));
    });

    test('GivenTheWaitingListScript_WhenRead_ThenItSaysWhatTheAppSaid', () {
      // Given
      final script = File('tool/$waitingListScriptSource').readAsStringSync();

      // Then — the app's words for an address it refuses before sending, the
      // API's for one it accepts, the wait a 429 asks for, and the API being
      // out of reach
      expect(script, contains("'Enter a valid email address.'"));
      expect(
        script,
        contains(
          "'Thanks. If the address is new, a confirmation email is on its "
          "way.'",
        ),
      );
      expect(script, contains("'Retry-After'"));
      expect(script, contains("'Too many requests. '"));
      expect(
        script,
        contains(
          "'Could not reach Heimdall. Check your connection and try again.'",
        ),
      );
    });

    test('GivenTheBuildTool_WhenRead_ThenItCopiesEveryScript', () {
      // Given
      final tool = File('tool/build_static_pages.dart')
          .readAsStringSync()
          .replaceAll(RegExp(r'\s+'), '')
          .replaceAll(',)', ')');

      // Then
      for (final (source, path) in <(String, String)>[
        ('pricingScriptSource', 'pricingScriptPath'),
        ('homeScriptSource', 'homeScriptPath'),
        ('waitingListScriptSource', 'waitingListScriptPath'),
      ]) {
        expect(
          tool,
          contains(
            r"File('tool/$"
            '$source'
            r"').copySync('$directory/$"
            '$path'
            "')",
          ),
        );
      }
    });

    test('GivenThePages_WhenBuilt_ThenNoneLinksTheRetiredWelcomeScreen', () {
      // When
      final pages = build();

      // Then — the app no longer has one
      for (final MapEntry(key: file, value: page) in pages.entries) {
        expect(page, isNot(contains('/welcome')), reason: file);
      }
    });

    test('GivenTheHomePage_WhenBuilt_ThenItIsAccessible', () {
      // When
      final page = build()['home.html']!;

      // Then — a skip link, the landmarks, one h1, pictures hidden from
      // screen readers, a visible focus, and no motion for those who ask
      expect(page, contains('<a class="skip" href="#content">'));
      for (final landmark in <String>['<header', '<main', '<footer', '<nav']) {
        expect(page, contains(landmark));
      }
      expect('<h1'.allMatches(page), hasLength(1));
      final svgs = RegExp('<svg[^>]*>').allMatches(page).toList();
      expect(svgs, isNotEmpty);
      for (final svg in svgs) {
        expect(svg.group(0), contains('aria-hidden="true"'));
        expect(svg.group(0), contains('focusable="false"'));
      }
      expect(page, contains(':focus-visible'));
      expect(page, contains('prefers-reduced-motion'));
    });

    test('GivenTheMark_WhenBuilt_ThenItIsTheBridgeOfTheFavicon', () {
      // Given — the tile and the two stroked arcs of web/favicon.svg, each
      // element with every attribute it draws by: shape, fill, stroke, its
      // width, caps and joins
      Map<String, String> attributes(String element) => {
        for (final match in RegExp(r' ([a-z-]+)="([^"]*)"').allMatches(element))
          if (match.group(1) != 'class') match.group(1)!: match.group(2)!,
      };
      List<Map<String, String>> shapes(String svg) =>
          RegExp('<(?:rect|path)[^>]*>')
              .allMatches(svg)
              .map((match) => attributes(match.group(0)!))
              .toList();
      final favicon = shapes(File('web/favicon.svg').readAsStringSync());

      // When
      final page = build()['home.html']!;
      final marks = RegExp('<svg class="mark [^>]*>([\\s\\S]*?)</svg>')
          .allMatches(page)
          .toList();

      // Then — every mark on the page draws as the favicon does
      expect(favicon, hasLength(3));
      expect(favicon[1], containsPair('stroke-width', '6'));
      expect(marks, isNotEmpty);
      for (final mark in marks) {
        expect(shapes(mark.group(0)!), favicon, reason: mark.group(0));
      }
      // and no rule paints over them: a rule that sets fill or stroke may
      // only match the pages' icons (`.icon`, drawn by `fill`), never a
      // selector able to match the mark's tile or arcs
      final css = RegExp('<style>([\\s\\S]*?)</style>')
          .firstMatch(page)!
          .group(1)!;
      var painting = 0;
      for (final rule in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(css)) {
        if (!RegExp(r'(^|;)\s*(fill|stroke)\s*:').hasMatch(rule.group(2)!)) {
          continue;
        }
        painting++;
        for (final selector in rule.group(1)!.split(',')) {
          expect(selector, contains('.icon'), reason: rule.group(0));
        }
      }
      expect(painting, greaterThan(0), reason: 'the icons are painted by CSS');
    });

    test('GivenTheSeller_WhenBuilt_ThenThePageNamesItAndMoneta', () {
      // When
      final page = main(build()['home.html']!);

      // Then — as the terms of service name them
      expect(page, contains('offered by Artur Rios'));
      expect(page, contains('Moneta, our own billing'));
      expect(page, contains('Stripe'));
      expect(page, contains('<a href="/terms">'));
      expect(page, contains('<a href="/refunds">'));
    });

    test('GivenTheContactAddress_WhenBuilt_ThenThePageGivesIt', () {
      // When
      final page = main(build()['home.html']!);

      // Then
      expect(
        page,
        contains('<a href="mailto:$contactEmail">$contactEmail</a>'),
      );
    });

    test('GivenTheContactAddress_WhenRead_ThenThePrivacyNoticePublishesIt', () {
      // Given — the address the terms and the refund policy point to
      final notice = File('assets/privacy/privacy_notice.md')
          .readAsStringSync();

      // Then
      expect(notice, contains('<$contactEmail>'));
    });

    test('GivenTheHomePage_WhenBuilt_ThenItLinksSignInAndTheWaitingList', () {
      // When
      final page = main(build()['home.html']!);

      // Then — sign-in in the app, the waiting list's form, the docs
      final header = RegExp('<header[^>]*>([\\s\\S]*?)</header>')
          .firstMatch(build()['home.html']!)!
          .group(1)!;
      expect(header, contains('href="/login">$signInLabel</a>'));
      expect(page, contains('href="#get-started">$requestAccessLabel</a>'));
      expect(page, contains('href="$documentationAddress">'));
      expect(page, contains('$readDocumentationLabel</a>'));
    });

    test('GivenTheHomePage_WhenBuilt_ThenEveryLinkIsAllowed', () {
      // When
      final page = build()['home.html']!;

      // Then — the rule the legal texts' links are held to
      final hrefs = RegExp('href="([^"]*)"')
          .allMatches(page)
          .map((match) => match.group(1)!);
      expect(hrefs, isNotEmpty);
      for (final href in hrefs) {
        final uri = Uri.parse(href);
        expect(
          !uri.hasScheme && !uri.hasAuthority ||
              uri.isScheme('https') && uri.host.isNotEmpty ||
              uri.isScheme('mailto'),
          isTrue,
          reason: href,
        );
      }
    });

    test('GivenTextWithMarkup_WhenBuilt_ThenItIsEscaped', () {
      // When
      final page = build(
        plans: const <PricingPlan>[
          PricingPlan(
            code: 'a"b',
            name: 'A & B',
            tagline: '<i>new</i>',
            scopes: 2,
            users: 3,
          ),
        ],
      )['home.html']!;

      // Then
      expect(page, contains('<h3>A &amp; B</h3>'));
      expect(page, contains('data-plan="a&quot;b"'));
      expect(page, contains('data-price="a&quot;b.monthly"'));
      expect(page, contains('&lt;i&gt;new&lt;/i&gt;'));
      expect(page, isNot(contains('<i>new')));
    });

    test('GivenTheHomePage_WhenBuilt_ThenItLoadsTheSessionScriptFirst', () {
      // When
      final page = build()['home.html']!;

      // Then — without defer, so a signed-in tab moves on before it paints
      expect(page, contains('<script src="/$homeScriptPath"></script>'));
    });

    test(
      'GivenThePlatformStore_WhenRead_ThenItsWebSessionEntryIsTheScripts',
      () {
        // Given — the options the application's store is really built with
        final options = const SecureTokenStore.platform().storage.webOptions;

        // Then — the tab's session storage, under `<publicKey>.<key>`
        expect(options.useSessionStorage, isTrue);
        expect(
          SecureTokenStore.webSessionEntry,
          '${options.publicKey}.heimdall.session.token',
        );
      },
    );

    test('GivenTheLockedWebStoragePlugin_WhenRead_ThenItIsTheOneChecked', () {
      // Given — the plugin names the session's entry; home.js repeats the
      // name it gave it in this version
      final lock = File('pubspec.lock').readAsStringSync();
      final version = RegExp(
        r'\n  flutter_secure_storage_web:\n(?:    .*\n)*?    version: "([^"]+)"',
      ).firstMatch(lock)?.group(1);

      // Then
      expect(
        version,
        '2.1.1',
        reason:
            'flutter_secure_storage_web changed: check that it still keeps a '
            "value in the tab's session storage under `<publicKey>.<key>`, as "
            'tool/static_pages/home.js expects, then update this version',
      );
    });

    test('GivenTheSessionScript_WhenRead_ThenItReadsTheAppsSessionEntry', () {
      // Given
      final script = File('tool/$homeScriptSource').readAsStringSync();

      // Then — the entry the app keeps a web session under, and the sign-in
      // route, which takes a signed-in tab home
      expect(script, contains("'${SecureTokenStore.webSessionEntry}'"));
      expect(script, contains('sessionStorage'));
      expect(script, contains("location.replace('/login')"));
    });

    test('GivenTheOtherPages_WhenBuilt_ThenNoneLoadsTheSessionScript', () {
      // When
      final pages = build()..remove('home.html');

      // Then
      for (final page in pages.values) {
        expect(page, isNot(contains(homeScriptPath)));
      }
    });
  });

  group('what a source may hold', () {
    Map<String, String> withTerms(String text) => buildStaticPages(
      termsOfService: text,
      refundPolicy: refunds,
      privacyNotice: privacy,
      apiBaseUrl: 'https://api.example.com',
    );

    for (final (name, text) in <(String, String)>[
      ('AnInlineTag', 'Read <span onclick="x()">this</span>.'),
      ('AnHtmlBlock', '# Terms\n\n<div>\nhidden\n</div>\n'),
      ('AScript', '# Terms\n\n<script>alert(1)</script>\n'),
      ('AComment', 'Text <!-- note --> more.'),
    ]) {
      test('Given${name}_WhenBuilt_ThenTheBuildFails', () {
        // Then — raw HTML would reach the page as it is
        expect(() => withTerms(text), throwsFormatException);
      });
    }

    for (final (name, href) in <(String, String)>[
      ('AJavascriptLink', 'javascript:alert(1)'),
      ('AnUppercaseJavascriptLink', 'JavaScript:alert(1)'),
      ('ADataLink', 'data:text/html,hi'),
      ('AnFtpLink', 'ftp://files.example.com/x'),
      ('AProtocolRelativeLink', '//evil.example/x'),
      ('AnHttpsLinkWithoutAHost', 'https:///x'),
    ]) {
      test('Given${name}_WhenBuilt_ThenTheBuildFails', () {
        // Then
        expect(() => withTerms('See [this]($href).'), throwsFormatException);
      });
    }

    test('GivenAnEntityEncodedScheme_WhenBuilt_ThenTheBuildFails', () {
      // Then — the parser decodes the entity, and the check sees the result
      expect(
        () => withTerms('See [x](&#106;avascript:alert(1)).'),
        throwsFormatException,
      );
    });

    test('GivenAReferenceStyleLink_WhenBuilt_ThenTheBuildFails', () {
      // Then — the definition is checked where the link is used
      expect(
        () => withTerms('See [x][r].\n\n[r]: javascript:alert(1)\n'),
        throwsFormatException,
      );
    });

    test('GivenAFencedCodeBlockWithMarkup_WhenBuilt_ThenItIsKeptEscaped', () {
      // When — code is text, not markup, so it is shown rather than refused
      final page = withTerms(
        '# Terms\n\n```\n<script>alert(1)</script>\n```\n',
      )['terms.html']!;

      // Then
      expect(
        page,
        contains(
          '<pre><code>&lt;script&gt;alert(1)&lt;/script&gt;\n</code></pre>',
        ),
      );
      expect(page, isNot(contains('<script>alert')));
    });

    test('GivenAnImageFromAnotherScheme_WhenBuilt_ThenTheBuildFails', () {
      // Then
      expect(
        () => withTerms('![logo](javascript:alert(1))'),
        throwsFormatException,
      );
    });

    test('GivenAnUnsafeLinkInThePrivacyNotice_WhenBuilt_ThenTheBuildFails', () {
      // Then — the notice is copied from the API, and checked as it comes
      expect(
        () => buildStaticPages(
          termsOfService: terms,
          refundPolicy: refunds,
          privacyNotice: '# Privacy\n\n[x](javascript:alert(1))\n',
          apiBaseUrl: 'https://api.example.com',
        ),
        throwsFormatException,
      );
    });

    test('GivenTheLinksALegalTextUses_WhenBuilt_ThenTheyAreKept', () {
      // When
      final page = withTerms(
        '[a](https://example.com/a) [b](http://example.com/b) '
        '[c](mailto:someone@example.com) <someone@example.com> '
        '[d](Other%20Document.md) [e](#section) '
        '<https://example.com/auto>\n\n'
        'Escaped text: a < b & c, and `<code>`.\n',
      )['terms.html']!;

      // Then
      for (final href in <String>[
        'https://example.com/a',
        'http://example.com/b',
        'mailto:someone@example.com',
        'Other%20Document.md',
        '#section',
        'https://example.com/auto',
      ]) {
        expect(page, contains('href="$href"'));
      }
      expect(page, contains('a &lt; b &amp; c'));
      expect(page, contains('<code>&lt;code&gt;</code>'));
    });
  });
}

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
