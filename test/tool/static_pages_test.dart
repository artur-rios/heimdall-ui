import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';

import '../../tool/src/static_pages.dart';

void main() {
  const terms = '''
# Terms

*Version 1.0*

## 1. Who

Offered by **Artur Rios** & co: <https://www.paddle.com/legal/x>.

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
  }) => buildStaticPages(
    termsOfService: terms,
    refundPolicy: refunds,
    privacyNotice: privacy,
    apiBaseUrl: apiBaseUrl,
    plans: plans,
  );

  const titles = <String, String>{
    'pricing.html': 'Pricing — Heimdall',
    'legal.html': 'Terms and policies — Heimdall',
    'terms.html': 'Terms of service — Heimdall',
    'privacy.html': 'Privacy notice — Heimdall',
    'refunds.html': 'Refund policy — Heimdall',
  };

  const paths = <String, String>{
    'pricing.html': '/pricing',
    'legal.html': '/legal',
    'terms.html': '/terms',
    'privacy.html': '/privacy',
    'refunds.html': '/refunds',
  };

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

      test(
        'Given${paths[file]}_WhenBuilt_ThenItsHeaderLinksTheWelcomePage',
        () {
          // When
          final page = build()[file]!;
          final header = RegExp('<header[^>]*>([\\s\\S]*?)</header>')
              .firstMatch(page)!
              .group(1)!;

          // Then
          expect(
            header,
            contains('<a class="brand" href="/welcome">Heimdall</a>'),
          );
        },
      );

      test('Given${paths[file]}_WhenBuilt_ThenItsFooterLinksEveryPage', () {
        // When
        final page = build()[file]!;
        final footer = RegExp('<footer[^>]*>([\\s\\S]*?)</footer>')
            .firstMatch(page)!
            .group(1)!;

        // Then — each page once, the page itself marked as the current one
        for (final path in paths.values) {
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
        expect(footer, contains('Paddle'));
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
        expect(page, isNot(contains('url(')));
      });
    }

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
          '<a href="https://www.paddle.com/legal/x">'
          'https://www.paddle.com/legal/x</a>',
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

    test('GivenTheTerms_WhenBuilt_ThenTheyNameTheSellerAndPaddle', () {
      // Then
      expect(pages['terms.html'], contains('offered by Artur Rios'));
      expect(
        pages['terms.html'],
        contains('<strong>Paddle is our merchant of record.</strong>'),
      );
    });

    test('GivenTheRefundPolicy_WhenBuilt_ThenItGivesFourteenDays', () {
      // Then
      expect(
        pages['refunds.html'],
        contains('ask within 14 days of the first payment'),
      );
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

    test('GivenThePlans_WhenBuilt_ThenEveryPriceReadsShownAtCheckout', () {
      // When
      final page = main(build()['pricing.html']!);

      // Then — a monthly and a yearly price per plan, until the script
      // replaces them
      for (final plan in pricingPlans) {
        for (final cycle in <String>['monthly', 'yearly']) {
          expect(
            page,
            contains(
              '<span data-price="${plan.code}.$cycle">'
              'Price shown at checkout</span>',
            ),
          );
        }
      }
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
