import 'dart:convert';

import 'package:heimdall_ui/features/privacy/domain/privacy_notice.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart';
import 'package:markdown/markdown.dart' as md;

/// The folder of the web build the pages are written to. nginx serves each
/// one at its own path: `/terms` is `static-pages/terms.html`.
const String staticPagesFolder = 'static-pages';

/// Where the pricing page's script is served from, under the web root.
const String pricingScriptPath = '$staticPagesFolder/pricing.js';

/// The pricing page's script, under `tool/`.
const String pricingScriptSource = 'static_pages/pricing.js';

/// Where the home page's script is served from, under the web root.
const String homeScriptPath = '$staticPagesFolder/home.js';

/// The home page's script, under `tool/`.
const String homeScriptSource = 'static_pages/home.js';

/// One page: its file, the path it is served at, its title and description.
typedef _Page = ({String file, String path, String title, String description});

/// The home page, at `/`: what Heimdall is, its plans in short, who sells
/// it, and the way in. Not one of the footer's pages: every page's header
/// links it from the brand, beside **Sign in**.
///
/// Its seller section restates the terms of service; a test holds the two to
/// the same words.
const _Page _home = (
  file: 'home.html',
  path: '/',
  title: 'Heimdall',
  description: 'Heimdall — $productHeadline $productSummary',
);

const _Page _pricing = (
  file: 'pricing.html',
  path: '/pricing',
  title: 'Pricing',
  description:
      "Heimdall's plans: how many scopes and users each allows, and its "
      'monthly and yearly price.',
);

const _Page _legal = (
  file: 'legal.html',
  path: '/legal',
  title: 'Terms and policies',
  description:
      "Heimdall's terms of service, privacy notice and refund policy, and "
      'its pricing.',
);

const _Page _terms = (
  file: 'terms.html',
  path: '/terms',
  title: 'Terms of service',
  description:
      'The terms of service of Heimdall, an identity service for '
      'applications offered by Artur Rios, with Paddle as merchant of record.',
);

const _Page _privacy = (
  file: 'privacy.html',
  path: '/privacy',
  title: 'Privacy notice',
  description:
      'What Heimdall holds about you, why, for how long, and what you can '
      'make it do.',
);

const _Page _refunds = (
  file: 'refunds.html',
  path: '/refunds',
  title: 'Refund policy',
  description:
      "Heimdall's refund policy: a full refund asked for within 14 days, "
      'paid back by Paddle, our merchant of record.',
);

/// The pages in the order the footer lists them.
const List<_Page> _pages = <_Page>[
  _pricing,
  _legal,
  _terms,
  _privacy,
  _refunds,
];

/// The public home, pricing and legal pages, by file name, for the web
/// build's [staticPagesFolder]: plain HTML that a visitor, a search engine or
/// the payment provider's review reads without running the Flutter app.
///
/// The home page says what the welcome screen says, from the same constants
/// (`product.dart` and [plans]), names the seller and the merchant of record
/// as the terms do, and gives the legal texts' contact address. Its script
/// ([homeScriptPath]) sends a tab that holds the app's session to `/login`,
/// which the app answers by going home: `/` is also the app's home screen's
/// address, so reloading it lands here.
///
/// The legal pages are the Markdown the app bundles ([termsOfService],
/// [refundPolicy], [privacyNotice]), so they cannot say anything the app's
/// screens do not. The pricing page lists [plans] with the public page's
/// wording; its script ([pricingScriptPath]) fills in the prices from
/// `GET /api/plans` on [apiBaseUrl], and until then, or if that fails, each
/// price reads [priceShownAtCheckout].
///
/// Throws an [ArgumentError] when [apiBaseUrl] is not an absolute http(s) URL
/// with a host and no query or fragment, and a [FormatException] when a text
/// holds raw HTML or a link that is not http(s), `mailto:` or relative.
/// The texts are trusted files, but the privacy notice is copied from the
/// API's repository: a page must not carry markup or a `javascript:` link
/// that nobody reviewed as such.
Map<String, String> buildStaticPages({
  required String termsOfService,
  required String refundPolicy,
  required String privacyNotice,
  required String apiBaseUrl,
  List<PricingPlan> plans = pricingPlans,
}) {
  final api = _apiBase(apiBaseUrl);

  return <String, String>{
    _home.file: _render(
      _home,
      _homeBody(plans),
      documentTitle: 'Heimdall — ${_withoutFullStop(productLine)}',
      script: '\n<script src="/$homeScriptPath"></script>',
      style: _homeStyle,
    ),
    _pricing.file: _render(
      _pricing,
      _pricingBody(plans),
      api: api,
      script: '\n<script src="/$pricingScriptPath" defer></script>',
    ),
    _legal.file: _render(_legal, _legalBody()),
    _terms.file: _render(_terms, _markdown(_terms, termsOfService)),
    _privacy.file: _render(
      _privacy,
      _markdown(
        _privacy,
        privacyNoticeBody(privacyNotice),
        resolveLink: (href) => resolvePrivacyNoticeLink(href).toString(),
      ),
    ),
    _refunds.file: _render(_refunds, _markdown(_refunds, refundPolicy)),
  };
}

/// [url] without its trailing slash, as the app's `AppConfig.apiBaseUrl` has
/// it, so the script's paths concatenate the same way.
String _apiBase(String url) {
  final uri = Uri.tryParse(url);

  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw ArgumentError.value(
      url,
      'apiBaseUrl',
      'must be an absolute http(s) URL with no query or fragment',
    );
  }

  return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}

const HtmlEscape _text = HtmlEscape(HtmlEscapeMode.element);
const HtmlEscape _attribute = HtmlEscape(HtmlEscapeMode.attribute);

/// [source] as HTML, with GitHub's tables and autolinks, as the app's
/// Markdown renderer reads it; [resolveLink] rewrites each link's address.
String _markdown(
  _Page page,
  String source, {
  String Function(String href)? resolveLink,
}) {
  final nodes = md.Document(extensionSet: md.ExtensionSet.gitHubFlavored)
      .parseLines(const LineSplitter().convert(source));

  final check = _SourceCheck(page.path);
  nodes.forEach(check.visit);

  if (resolveLink != null) {
    final resolver = _LinkResolver(resolveLink);
    nodes.forEach(resolver.visit);
  }

  return '<article>\n${md.renderToHtml(nodes).trim()}\n</article>';
}

/// Refuses what a legal text must not put on its page.
///
/// The parser escapes ordinary text as it reads it, so a text node that still
/// holds `<` is raw HTML (a tag, a block or a comment), which the renderer
/// would write out as it is. A link or image address must be http(s) with a
/// host, `mailto:`, or relative to the document (no scheme and no host).
class _SourceCheck {
  const _SourceCheck(this.page);

  final String page;

  void visit(md.Node node) {
    if (node is md.Text && node.text.contains('<')) {
      throw FormatException(
        '$page: raw HTML is not allowed in a legal text',
        node.text.trim(),
      );
    }

    if (node is! md.Element) {
      return;
    }

    for (final attribute in <String>['href', 'src']) {
      final address = node.attributes[attribute];

      if (address != null && !_isAllowedAddress(address)) {
        throw FormatException(
          '$page: a link must be http(s), mailto: or relative',
          address,
        );
      }
    }

    node.children?.forEach(visit);
  }
}

bool _isAllowedAddress(String address) {
  final uri = Uri.tryParse(address);

  if (uri == null) {
    return false;
  }

  if (!uri.hasScheme) {
    return !uri.hasAuthority;
  }

  return switch (uri.scheme) {
    'http' || 'https' => uri.host.isNotEmpty,
    'mailto' => true,
    _ => false,
  };
}

/// Rewrites every link's address with [resolve].
class _LinkResolver {
  const _LinkResolver(this.resolve);

  final String Function(String href) resolve;

  void visit(md.Node node) {
    if (node is! md.Element) {
      return;
    }

    final href = node.attributes['href'];

    if (node.tag == 'a' && href != null) {
      node.attributes['href'] = resolve(href);
    }

    node.children?.forEach(visit);
  }
}

String _withoutFullStop(String text) =>
    text.endsWith('.') ? text.substring(0, text.length - 1) : text;

/// A link to [href], which must pass the legal texts' rule
/// ([_isAllowedAddress]), reading [label].
String _link(String href, String label, {String? className}) {
  if (!_isAllowedAddress(href)) {
    throw FormatException(
      '${_home.path}: a link must be http(s), mailto: or relative',
      href,
    );
  }

  final attribute = className == null
      ? ''
      : ' class="${_attribute.convert(className)}"';

  return '<a$attribute href="${_attribute.convert(href)}">'
      '${_text.convert(label)}</a>';
}

String _homeBody(List<PricingPlan> plans) {
  String text(String value) => _text.convert(value);

  String point(ProductPoint point) =>
      '<li>\n<h3>${text(point.title)}</h3>\n<p>${text(point.body)}</p>\n</li>';

  final features = productFeatures.map(point).join('\n');
  final steps = howItWorksSteps.map(point).join('\n');
  final planList = plans
      .map((plan) {
        final limits = planFeatures(
          scopes: plan.scopes,
          users: plan.users,
        ).take(2).join(', ');

        return '<li><strong>${text(plan.name)}</strong> — '
            '${text(limits)}. ${text(plan.tagline)}</li>';
      })
      .join('\n');

  return '''
<section class="hero">
<p class="badge">${text(inviteOnlyBadge)}</p>
<h1>${text(productHeadline)}</h1>
<p class="lead">${text(productSummary)}</p>
<p class="actions">${_link('/login', 'Sign in', className: 'button')}
${_link('/welcome', joinWaitingListLabel)}
${_link(documentationAddress, readDocumentationLabel)}</p>
<p class="note">${text(inviteOnlyNotice)}</p>
</section>
<section aria-labelledby="features">
<h2 id="features">${text(featuresHeading)}</h2>
<p class="lead">${text(featuresSummary)}</p>
<ul class="points">
$features
</ul>
</section>
<section aria-labelledby="how-it-works">
<h2 id="how-it-works">${text(howItWorksHeading)}</h2>
<p class="lead">${text(howItWorksSummary)}</p>
<ol class="steps">
$steps
</ol>
</section>
<section aria-labelledby="plans">
<h2 id="plans">${text(plansHeading)}</h2>
<p class="lead">${text(pricingSummary)}</p>
<ul class="links">
$planList
</ul>
<p>${_link(_pricing.path, 'See the plans and their prices')}</p>
</section>
<section aria-labelledby="seller">
<h2 id="seller">Who sells Heimdall</h2>
<p>Heimdall is an identity service for applications, offered by Artur Rios.
Orders are placed with Paddle.com, our merchant of record, which sells you the
subscription, takes the payment, charges any sales tax or VAT, and issues the
invoice. See the ${_link(_terms.path, 'terms of service')} and the
${_link(_refunds.path, 'refund policy')}.</p>
<p>Questions, or anything about your data or a refund:
${_link('mailto:$contactEmail', contactEmail)}</p>
</section>''';
}

String _legalBody() {
  String item(_Page page, String about) =>
      '<li><a href="${page.path}">${page.title}</a> — $about</li>';

  return '''
<h1>${_legal.title}</h1>
<p class="lead">The terms Heimdall is offered on, how it handles personal data,
and how a payment is refunded. Heimdall is offered by Artur Rios; Paddle.com is
the merchant of record for every order.</p>
<ul class="links">
${item(_terms, 'what you agree to as a customer: plans and payment, limits, your data, and ending.')}
${item(_privacy, 'what is held about you, why, for how long, and what you can make it do.')}
${item(_refunds, 'a full refund asked for within 14 days, and how to ask.')}
${item(_pricing, 'the plans, their limits and their prices.')}
</ul>''';
}

String _pricingBody(List<PricingPlan> plans) {
  final cards = plans.map(_planCard).join('\n');
  final largest = plans.last;
  final contact = _attribute.convert(largerNeedsContact.toString());

  return '''
<h1>${_pricing.title}</h1>
<p class="lead">${_text.convert(pricingSummary)}</p>
<div class="plans">
$cards
</div>
<p>Need more than ${largest.scopes} scopes or ${groupThousands(largest.users)} users?
<a href="$contact">Contact us</a></p>
<p class="note">Orders are placed with Paddle.com, our merchant of record, which adds any sales tax or VAT at checkout. See the
<a href="${_terms.path}">terms of service</a> and the
<a href="${_refunds.path}">refund policy</a>.</p>''';
}

String _planCard(PricingPlan plan) {
  final code = _attribute.convert(plan.code);

  String price(String cycle, String label) =>
      '<div><dt>$label</dt><dd><span data-price="$code.$cycle">'
      '$priceShownAtCheckout</span></dd></div>';

  final features = planFeatures(
    scopes: plan.scopes,
    users: plan.users,
  ).map((feature) => '<li>${_text.convert(feature)}</li>').join('\n');
  final badge = plan.popular ? '<p class="badge">Most popular</p>\n' : '';

  return '''
<section class="plan${plan.popular ? ' popular' : ''}" data-plan="$code">
<h2>${_text.convert(plan.name)}</h2>
$badge<p>${_text.convert(plan.tagline)}</p>
<dl class="prices">
${price('monthly', 'Monthly')}
${price('yearly', _text.convert(yearlyPricesLabel))}
</dl>
<ul>
$features
</ul>
</section>''';
}

/// [page] with the header and footer every page shares. [documentTitle]
/// replaces the `<title>` of `<page title> — Heimdall`; [script] is the
/// page's script element, if it has one, and [style] adds to the shared
/// stylesheet.
String _render(
  _Page page,
  String body, {
  String? api,
  String? documentTitle,
  String script = '',
  String style = '',
}) {
  final links = _pages
      .map((other) {
        final current = other.path == page.path ? ' aria-current="page"' : '';

        return '<li><a href="${other.path}"$current>${other.title}</a></li>';
      })
      .join('\n');
  final apiAttribute = api == null
      ? ''
      : ' data-api-base-url="${_attribute.convert(api)}"';

  return '''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${documentTitle ?? '${page.title} — Heimdall'}</title>
<meta name="description" content="${_attribute.convert(page.description)}">
<link rel="icon" type="image/png" href="/favicon.png">
<style>$_style$style</style>$script
</head>
<body>
<a class="skip" href="#content">Skip to the content</a>
<header>
<nav aria-label="Heimdall">
<a class="brand" href="/welcome">Heimdall</a>
<a href="/login">Sign in</a>
</nav>
</header>
<main id="content"$apiAttribute>
$body
</main>
<footer>
<nav aria-label="Pricing and policies">
<ul>
$links
</ul>
</nav>
<p>Heimdall is offered by Artur Rios. Paddle.com is the merchant of record for every order.</p>
</footer>
</body>
</html>
''';
}

/// The pages' one stylesheet, inline: the Content-Security-Policy allows
/// inline styles and nothing from another origin. The colours are the app's
/// theme, from its seed colour, light and dark.
const String _style = '''
:root{color-scheme:light dark;--fg:#1a1c1e;--muted:#43474e;--bg:#fdfcff;--card:#f3f4f9;--line:#c3c6cf;--accent:#1b5e9c}
@media (prefers-color-scheme:dark){:root{--fg:#e2e2e6;--muted:#c3c6cf;--bg:#111318;--card:#1d2024;--line:#43474e;--accent:#a3c9ff}}
*{box-sizing:border-box}
body{margin:0;font:1rem/1.6 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--fg);background:var(--bg)}
a{color:var(--accent)}
.skip{position:absolute;left:-999px}.skip:focus{left:1rem;top:1rem;background:var(--bg);padding:.5rem}
header,main,footer{max-width:62rem;margin:0 auto;padding:1rem 1.25rem}
header nav{display:flex;justify-content:space-between;align-items:center}
.brand{font-weight:800;font-size:1.25rem;text-decoration:none;color:var(--fg)}
main{min-height:60vh}
article{max-width:47.5rem}
h1{line-height:1.25}
table{border-collapse:collapse;margin:1rem 0}
th,td{border:1px solid var(--line);padding:.4rem .6rem;text-align:left;vertical-align:top}
blockquote{margin:1rem 0;padding:.25rem 1rem;border-left:4px solid var(--line);color:var(--muted)}
.lead,.note{color:var(--muted)}
.links li{margin-bottom:.5rem}
.plans{display:grid;gap:1.25rem;grid-template-columns:repeat(auto-fit,minmax(16rem,1fr));margin:2rem 0}
.plan{background:var(--card);border:1px solid var(--line);border-radius:1rem;padding:1.5rem}
.plan.popular{border:2px solid var(--accent)}
.plan h2{margin:0}
.badge{display:inline-block;margin:.5rem 0 0;padding:.1rem .6rem;border-radius:999px;background:var(--accent);color:var(--bg);font-size:.875rem;font-weight:600}
.prices div{display:flex;justify-content:space-between;gap:1rem;border-top:1px solid var(--line);padding:.5rem 0}
.prices dd{margin:0;font-weight:700;text-align:right}
footer{border-top:1px solid var(--line);color:var(--muted);font-size:.9rem}
footer ul{list-style:none;padding:0;display:flex;flex-wrap:wrap;gap:.5rem 1.5rem}''';

/// What the home page adds to [_style]: its hero, its feature cards and its
/// steps. Only the home page carries it, so the other pages stay as they are.
const String _homeStyle = '''
.hero{padding:1.5rem 0}
.hero h1{font-size:clamp(2rem,5vw,3rem);margin:1rem 0}
.actions{display:flex;flex-wrap:wrap;align-items:center;gap:.75rem 1.5rem}
.button{display:inline-block;padding:.6rem 1.5rem;border-radius:999px;background:var(--accent);color:var(--bg);font-weight:600;text-decoration:none}
section{margin:2.5rem 0}
.points{list-style:none;padding:0;display:grid;gap:1.25rem;grid-template-columns:repeat(auto-fit,minmax(16rem,1fr))}
.points li{background:var(--card);border:1px solid var(--line);border-radius:1rem;padding:1.25rem}
.points h3,.steps h3{margin:0 0 .25rem;font-size:1.1rem}
.points p,.steps p{margin:0;color:var(--muted)}
.steps li{margin-bottom:1rem}''';
