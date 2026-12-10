import 'dart:convert';

import 'package:heimdall_ui/features/privacy/domain/privacy_notice.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart';
import 'package:heimdall_ui/shared/formatting/money_format.dart';
import 'package:markdown/markdown.dart' as md;

import 'material_icons.dart';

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

/// Where the waiting list's script is served from, under the web root.
const String waitingListScriptPath = '$staticPagesFolder/waiting-list.js';

/// The waiting list's script, under `tool/`.
const String waitingListScriptSource = 'static_pages/waiting-list.js';

/// The `id` of the home page's waiting-list form, which its script sends.
const String waitingListFormId = 'waiting-list-form';

/// Where the web image serves the Roboto the app draws its text in: Flutter
/// copies it there when the build is told not to use its CDN
/// (`--no-web-resources-cdn`, as the Dockerfile builds). The pages load it
/// from there; a build without it leaves them the system's fonts.
const String bundledRobotoPath = 'assets/fonts/fallback/Roboto-Regular.ttf';

/// One page: its file, the path it is served at, its title and description.
typedef _Page = ({String file, String path, String title, String description});

/// The home page, at `/`: what Heimdall is and does, how it works, its plans
/// and the waiting list's form, then who sells it.
/// Every page's top bar links it from the brand, and its bands from
/// **Plans** and **Join the waiting list**.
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

/// The About page: what Heimdall is, who makes and sells it, and how to reach
/// them. The app has an About screen at the same address, which its own
/// navigation still shows; a full load of `/about`, as a crawler or the
/// payment provider's review makes, gets this page instead of the app's empty
/// shell.
const _Page _about = (
  file: 'about.html',
  path: '/about',
  title: 'About',
  description:
      'About Heimdall, an identity service for applications offered by Artur '
      'Rios: what it is, who sells it and how to reach them.',
);

/// The public home, pricing, About and legal pages, by file name, for the web
/// build's [staticPagesFolder]: plain HTML that a visitor, a search engine or
/// the payment provider's review reads without running the Flutter app.
///
/// The home page is Heimdall's public face (UI-45), in the app's design: its
/// bands say what `product.dart` and [plans] say, with Material icons
/// (`material_icons.dart`) and the mark drawn as inline SVG. Its waiting-list
/// form is sent by [waitingListScriptPath] to `POST /api/waiting-list` on
/// [apiBaseUrl]; without JavaScript the form stays hidden, and a note says
/// so. It names the seller and the merchant of record as the terms do, and
/// gives the legal texts' contact address. Its plans' prices are the pricing
/// page's. Its first script
/// ([homeScriptPath]) sends a tab that holds the app's session to `/login`,
/// which the app answers by going home: `/` is also the app's home screen's
/// address, so reloading it lands here.
///
/// Every page shares the home page's top bar and footer.
///
/// The legal pages are the Markdown the app bundles ([termsOfService],
/// [refundPolicy], [privacyNotice]), so they cannot say anything the app's
/// screens do not. The pricing page lists [plans] with the public page's
/// wording and each plan's listed prices, so that they read without
/// JavaScript; its script ([pricingScriptPath]) replaces a price with the one
/// `GET /api/plans` on [apiBaseUrl] gives, and leaves it when the API gives
/// none or does not answer.
///
/// Every page's footer gives [year], the year the pages are built in by
/// default: the image is built for each release, so the year is that of the
/// release.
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
  int? year,
}) {
  final api = _apiBase(apiBaseUrl);
  final copyrightYear = year ?? DateTime.now().year;

  return <String, String>{
    _home.file: _render(
      _home,
      _homeBody(plans),
      year: copyrightYear,
      api: api,
      documentTitle: 'Heimdall — ${_withoutFullStop(productLine)}',
      script:
          '\n<script src="/$homeScriptPath"></script>'
          '\n<script src="/$pricingScriptPath" defer></script>'
          '\n<script src="/$waitingListScriptPath" defer></script>',
      style: _homeStyle,
      mainClass: 'home',
    ),
    _pricing.file: _render(
      _pricing,
      _pricingBody(plans),
      year: copyrightYear,
      api: api,
      script: '\n<script src="/$pricingScriptPath" defer></script>',
    ),
    _legal.file: _render(_legal, _legalBody(), year: copyrightYear),
    _about.file: _render(_about, _aboutBody(), year: copyrightYear),
    _terms.file: _render(
      _terms,
      _markdown(_terms, termsOfService),
      year: copyrightYear,
    ),
    _privacy.file: _render(
      _privacy,
      _markdown(
        _privacy,
        privacyNoticeBody(privacyNotice),
        resolveLink: (href) => resolvePrivacyNoticeLink(href).toString(),
      ),
      year: copyrightYear,
    ),
    _refunds.file: _render(
      _refunds,
      _markdown(_refunds, refundPolicy),
      year: copyrightYear,
    ),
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
String _link(String href, String label, {String? className}) =>
    _anchor(href, _text.convert(label), className: className);

/// A link to [href], which must pass the legal texts' rule
/// ([_isAllowedAddress]), holding [html]: markup the caller built from
/// escaped text.
String _anchor(String href, String html, {String? className}) {
  if (!_isAllowedAddress(href)) {
    throw FormatException(
      '${_home.path}: a link must be http(s), mailto: or relative',
      href,
    );
  }

  final attribute = className == null
      ? ''
      : ' class="${_attribute.convert(className)}"';

  return '<a$attribute href="${_attribute.convert(href)}">$html</a>';
}

/// [icon] as inline SVG, [size] pixels square, in the text's colour. Hidden
/// from assistive technology: each stands beside the words it illustrates.
String _icon(MaterialIcon icon, int size) =>
    '<svg class="icon" viewBox="0 0 24 24" width="$size" height="$size" '
    'aria-hidden="true" focusable="false"><path d="${icon.path}"/></svg>';

/// Heimdall's mark, [size] pixels square: `web/favicon.svg`'s shield and
/// keyhole on its rounded square. [kind] names where it stands (`bar`,
/// `hero`, `card` or `footer`); the stylesheet colours it for that place.
/// Hidden from assistive technology: the name is always beside it, or it is
/// decoration.
String _mark(String kind, int size) =>
    '<svg class="mark mark-$kind" viewBox="0 0 64 64" width="$size" '
    'height="$size" aria-hidden="true" focusable="false">'
    '<rect class="mark-square" width="64" height="64" rx="14"/>'
    '<path class="mark-shield" '
    'd="M32 8 L52 15 V31 C52 44 43.5 53 32 57 C20.5 53 12 44 12 31 V15 Z"/>'
    '<circle class="mark-hole" cx="32" cy="28" r="6"/>'
    '<path class="mark-hole" d="M28.5 31 H35.5 L37.5 44 H26.5 Z"/></svg>';

/// A band's heading and the line beneath it, centred; [id] is the band's.
String _sectionHeading(String id, String title, String subtitle) =>
    '<div class="section-heading">\n'
    '<h2 id="$id-heading">${_text.convert(title)}</h2>\n'
    '<p>${_text.convert(subtitle)}</p>\n'
    '</div>';

/// The home page: the hero, the features, how it works, the plans and the
/// waiting list, then who sells Heimdall. Each band is a `<section>` named by
/// its heading; the top bar's and the buttons' links jump to them.
String _homeBody(List<PricingPlan> plans) {
  String text(String value) => _text.convert(value);

  final tiles = <String>[
    for (final (index, feature) in productFeatures.indexed)
      '<li class="tile"><span class="tile-icon">'
          '${_icon(featureIcons[index], 26)}</span>\n'
          '<h3>${text(feature.title)}</h3>\n'
          '<p>${text(feature.body)}</p></li>',
  ].join('\n');
  final steps = <String>[
    for (final (index, step) in howItWorksSteps.indexed)
      '<li><span class="step-number" aria-hidden="true">${index + 1}</span>\n'
          '<h3>${text(step.title)}</h3>\n'
          '<p>${text(step.body)}</p></li>',
  ].join('\n');
  final cards = plans.map(_homePlanCard).join('\n');
  final largest = plans.last;

  return '''
<section id="top" class="hero" aria-labelledby="top-heading">
<div class="wrap hero-row">
<div class="hero-text">
<p class="hero-badge">${_icon(markEmailUnreadOutlinedIcon, 16)}<span>${text(inviteOnlyBadge)}</span></p>
<h1 id="top-heading">${text(productHeadline)}</h1>
<p class="hero-lead">${text(productSummary)}</p>
<p class="hero-actions">${_link('#waiting-list', joinWaitingListLabel, className: 'button hero-filled')}
${_anchor(documentationAddress, '${_icon(menuBookOutlinedIcon, 20)}${text(readDocumentationLabel)}', className: 'button hero-outlined')}</p>
</div>
<div class="hero-art" aria-hidden="true"><div class="ring ring-outer"><div class="ring ring-inner">${_mark('hero', 220)}</div></div></div>
</div>
</section>
<section id="features" class="band" aria-labelledby="features-heading">
<div class="wrap">
${_sectionHeading('features', featuresHeading, featuresSummary)}
<ul class="tiles">
$tiles
</ul>
</div>
</section>
<section id="how-it-works" class="band band-low" aria-labelledby="how-it-works-heading">
<div class="wrap">
${_sectionHeading('how-it-works', howItWorksHeading, howItWorksSummary)}
<ol class="steps">
$steps
</ol>
</div>
</section>
<section id="plans" class="band" aria-labelledby="plans-heading">
<div class="wrap">
${_sectionHeading('plans', plansHeading, pricingSummary)}
<div class="cycle" role="radiogroup" aria-labelledby="plans-heading"><input type="radio" name="cycle" id="cycle-monthly" checked><label for="cycle-monthly">${text(monthlyPricesLabel)}</label><input type="radio" name="cycle" id="cycle-yearly"><label for="cycle-yearly">${text(yearlyPricesLabel)}</label></div>
<ul class="plan-cards">
$cards
</ul>
<p class="larger">${text(largerNeedsQuestion(scopes: largest.scopes, users: largest.users))} ${_link(largerNeedsContact.toString(), contactUsLabel)}</p>
</div>
</section>
<section id="waiting-list" class="band band-waiting" aria-labelledby="waiting-list-heading">
<div class="wrap">
<div class="waiting-card">
${_mark('card', 56)}
<h2 id="waiting-list-heading">${text(waitingListHeading)}</h2>
<p>${text(inviteOnlyNotice)}</p>
<form id="$waitingListFormId" class="waiting-form" novalidate hidden>
<label for="waiting-list-email">Email</label>
<input id="waiting-list-email" name="email" type="email" autocomplete="email" required aria-describedby="waiting-list-privacy waiting-list-status">
<p id="waiting-list-privacy" class="waiting-privacy">We use your address only to invite you, and keep it as the ${_link(_privacy.path, 'privacy notice')} says.</p>
<button type="submit" class="button filled">${text(joinWaitingListLabel)}</button>
<p id="waiting-list-status" class="waiting-status" role="status" aria-live="polite"></p>
</form>
<noscript><p class="waiting-note">Turn on JavaScript to join the waiting list, or write to ${_link('mailto:$contactEmail', contactEmail)}.</p></noscript>
</div>
</div>
</section>
<section id="seller" class="band band-seller" aria-labelledby="seller-heading">
<div class="wrap seller">
<h2 id="seller-heading">Who sells Heimdall</h2>
<p>Heimdall is an identity service for applications, offered by Artur Rios.
Orders are placed with Paddle.com, our merchant of record, which sells you the
subscription, takes the payment, charges any sales tax or VAT, and issues the
invoice. See the ${_link(_terms.path, 'terms of service')} and the
${_link(_refunds.path, 'refund policy')}.</p>
<p>Questions, or anything about your data or a refund:
${_link('mailto:$contactEmail', contactEmail)}</p>
</div>
</section>''';
}

/// A plan's card on the home page: its name (and the popular plan's badge), tagline, monthly and yearly price
/// (the stylesheet shows the chosen one; [pricingScriptPath] puts in the
/// API's),
/// its features, and the way to the waiting list.
String _homePlanCard(PricingPlan plan) {
  final code = _attribute.convert(plan.code);

  String price(String cycle) =>
      '<p class="plan-price" data-cycle="$cycle">'
      '${_listedPrice(plan, cycle)}</p>';

  final features = planFeatures(scopes: plan.scopes, users: plan.users)
      .map(
        (feature) =>
            '<li>${_icon(checkCircleIcon, 20)}${_text.convert(feature)}</li>',
      )
      .join('\n');
  final badge = plan.popular
      ? ' <span class="plan-badge">${_text.convert(popularPlanBadge)}</span>'
      : '';
  final join = _link(
    '#waiting-list',
    joinWaitingListLabel,
    className: plan.popular ? 'button filled' : 'button outlined',
  );

  return '''
<li class="plan-card${plan.popular ? ' popular' : ''}" data-plan="$code">
<div class="plan-name"><h3>${_text.convert(plan.name)}</h3>$badge</div>
<p class="plan-tagline">${_text.convert(plan.tagline)}</p>
${price('monthly')}
${price('yearly')}
<hr>
<ul class="plan-features">
$features
</ul>
$join
</li>''';
}

/// [plan]'s listed price for [cycle] (`monthly` or `yearly`) in its slot,
/// written as [pricingScriptPath] writes the API's: the amount and the period
/// in spans of their own.
String _listedPrice(PricingPlan plan, String cycle) {
  final yearly = cycle == 'yearly';
  final amount = formatMoney(
    yearly ? plan.listedYearlyPrice : plan.listedMonthlyPrice,
    listedPricesCurrency,
  );

  return '<span data-price="${_attribute.convert(plan.code)}.$cycle">'
      '<span class="amount">${_text.convert(amount)}</span> '
      '<span class="per">/ ${yearly ? 'year' : 'month'}</span></span>';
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

/// The About page's text: the product in the home page's words, the seller and
/// the merchant of record as the home page names them, the contact address,
/// and the links the app's About screen gives.
String _aboutBody() =>
    '''
<h1>About Heimdall</h1>
<p class="lead">${_text.convert(productHeadline)} ${_text.convert(productSummary)}</p>
<h2>Who makes and sells it</h2>
<p>Heimdall is an identity service for applications, offered by Artur Rios
(${_link(authorAddress, _withoutScheme(authorAddress))}). Orders are placed
with Paddle.com, our merchant of record, which sells you the subscription,
takes the payment, charges any sales tax or VAT, and issues the invoice.</p>
<h2>Contact</h2>
<p>Questions, or anything about your data or a refund:
${_link('mailto:$contactEmail', contactEmail)}</p>
<h2>More</h2>
<ul class="links">
<li>${_link(documentationAddress, documentationLinkLabel)} — how to connect an app to Heimdall.</li>
<li>${_link(_pricing.path, pricingLinkLabel)} — the plans, their limits and their prices.</li>
<li>${_link(_legal.path, termsAndPoliciesLinkLabel)} — the terms of service, privacy notice and refund policy.</li>
<li>${_link(supportAddress, 'Support the project')}</li>
</ul>''';

/// [address] without its `https://`, as a link's text.
String _withoutScheme(String address) =>
    address.replaceFirst(RegExp('^https?://'), '');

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
      '<div><dt>$label</dt><dd>${_listedPrice(plan, cycle)}</dd></div>';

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

/// [page] with the top bar and footer every page shares, which link the
/// static pages, sign-in and the documentation. [documentTitle] replaces the `<title>` of
/// `<page title> — Heimdall`; [script] is the page's script elements, if it
/// has any, [style] adds to the shared stylesheet, [mainClass] names the
/// page's `<main>`, and [year] is the footer's.
String _render(
  _Page page,
  String body, {
  required int year,
  String? api,
  String? documentTitle,
  String script = '',
  String style = '',
  String? mainClass,
}) {
  // The home page's own bands, or the home page's from any other page.
  final home = page.path == _home.path ? '' : _home.path;

  String item(String href, String label) {
    final current = href == page.path ? ' aria-current="page"' : '';

    return '<li><a href="${_attribute.convert(href)}"$current>'
        '${_text.convert(label)}</a></li>';
  }

  String column(String id, String title, List<String> items) =>
      '<nav aria-labelledby="footer-$id">\n'
      '<h2 id="footer-$id">${_text.convert(title)}</h2>\n'
      '<ul>\n${items.join('\n')}\n</ul>\n'
      '</nav>';

  final columns = <String>[
    column('product', footerProductTitle, <String>[
      item('$home#plans', plansLinkLabel),
      item(_pricing.path, pricingLinkLabel),
      item(documentationAddress, documentationLinkLabel),
    ]),
    column('legal', footerLegalTitle, <String>[
      item(_legal.path, termsAndPoliciesLinkLabel),
      item(_privacy.path, privacyNoticeLinkLabel),
      item(_terms.path, termsOfServiceLinkLabel),
      item(_refunds.path, refundPolicyLinkLabel),
    ]),
    column('account', footerAccountTitle, <String>[
      item('/login', signInLabel),
      item('/about', aboutLinkLabel),
    ]),
  ].join('\n');
  final apiAttribute = api == null
      ? ''
      : ' data-api-base-url="${_attribute.convert(api)}"';
  final classAttribute = mainClass == null ? '' : ' class="$mainClass"';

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
<header class="bar">
<div class="wrap bar-row">
<a class="brand" href="/">${_mark('bar', 34)}<span>Heimdall</span></a>
<nav aria-label="Heimdall">
${_link('$home#plans', plansLinkLabel, className: 'text-button wide-only')}
${_link(documentationAddress, documentationLinkLabel, className: 'text-button wide-only')}
${_link('/login', signInLabel, className: 'text-button')}
${_link('$home#waiting-list', joinWaitingListLabel, className: 'button filled small not-compact')}
</nav>
</div>
</header>
<main id="content"$classAttribute$apiAttribute>
$body
</main>
<footer class="site-footer">
<div class="wrap">
<div class="footer-columns">
<div class="footer-brand">
<p class="footer-name">${_mark('footer', 32)}<span>Heimdall</span></p>
<p class="footer-line">${_text.convert(productLine)}</p>
</div>
$columns
</div>
<hr>
<p class="footer-small">© $year Heimdall</p>
<p class="footer-small">Heimdall is offered by Artur Rios. Paddle.com is the merchant of record for every order.</p>
</div>
</footer>
</body>
</html>
''';
}

/// The pages' one stylesheet, inline: the Content-Security-Policy allows
/// inline styles and nothing from another origin. The colours are the app's
/// theme (`lib/app/theme.dart`): `ColorScheme.fromSeed` of its seed colour,
/// light and dark, which the browser picks as the app follows the system.
/// The text is the Roboto the app draws in, from [bundledRobotoPath]: one
/// regular face, which the browser makes bold as the app's engine does; the
/// system's Roboto or sans-serif where the build has none. The top bar and
/// the footer follow the app's window classes: compact below 600 pixels,
/// medium below 960, expanded from there, and at most 1120 pixels of
/// content. With a
/// mouse, controls are 8 pixels shorter, as the app's
/// `VisualDensity.adaptivePlatformDensity` makes them on a desktop.
const String _style =
    '''
:root{color-scheme:light dark;--primary:#38608f;--on-primary:#fff;--primary-container:#d2e4ff;--on-primary-container:#1c4875;--surface:#f8f9ff;--surface-low:#f2f3fa;--on-surface:#191c20;--on-surface-variant:#43474e;--outline:#73777f;--outline-variant:#c3c6cf;--secondary-container:#d7e3f8;--on-secondary-container:#3c4858;--error:#ba1a1a;--glow:rgba(56,96,143,.14);--hero:#38608f;--hero-deep:#233c59;--hero-fg:#fff;--hero-fg-88:rgba(255,255,255,.88);--hero-fg-28:rgba(255,255,255,.28);--hero-fg-14:rgba(255,255,255,.14);--hero-fg-12:rgba(255,255,255,.12);--hero-fg-08:rgba(255,255,255,.08);--hero-fg-05:rgba(255,255,255,.05);--footer:#2e3035;--footer-fg:#eff0f7;--footer-muted:rgba(239,240,247,.7);--footer-line:rgba(239,240,247,.15);--footer-accent:#a2c9fe;--fg:var(--on-surface);--muted:var(--on-surface-variant);--bg:var(--surface);--card:var(--surface-low);--line:var(--outline-variant);--accent:var(--primary)}
@media (prefers-color-scheme:dark){:root{--primary:#a2c9fe;--on-primary:#00325a;--primary-container:#1c4875;--on-primary-container:#d2e4ff;--surface:#111418;--surface-low:#191c20;--on-surface:#e1e2e8;--on-surface-variant:#c3c6cf;--outline:#8d9199;--outline-variant:#43474e;--secondary-container:#3c4858;--on-secondary-container:#d7e3f8;--error:#ffb4ab;--glow:rgba(162,201,254,.14);--hero:#1c4875;--hero-deep:#0f2840;--hero-fg:#d2e4ff;--hero-fg-88:rgba(210,228,255,.88);--hero-fg-28:rgba(210,228,255,.28);--hero-fg-14:rgba(210,228,255,.14);--hero-fg-12:rgba(210,228,255,.12);--hero-fg-08:rgba(210,228,255,.08);--hero-fg-05:rgba(210,228,255,.05);--footer:#0b0e13;--footer-fg:#e1e2e8;--footer-muted:rgba(225,226,232,.7);--footer-line:rgba(225,226,232,.15);--footer-accent:#a2c9fe}}
@font-face{font-family:"Heimdall Roboto";src:url(/$bundledRobotoPath) format("truetype");font-display:swap}
*{box-sizing:border-box}
@media (prefers-reduced-motion:no-preference){html{scroll-behavior:smooth}}
body{margin:0;font:1rem/1.6 "Heimdall Roboto",Roboto,system-ui,-apple-system,"Segoe UI","Helvetica Neue",Arial,sans-serif;color:var(--fg);background:var(--bg)}
a{color:var(--accent)}
:focus-visible{outline:3px solid var(--primary);outline-offset:2px}
[id]{scroll-margin-top:84px}
.skip{position:absolute;left:-999px;z-index:20}.skip:focus{left:1rem;top:1rem;background:var(--bg);padding:.5rem}
.wrap{max-width:1120px;margin:0 auto}
.icon{fill:currentColor;flex:none}
.mark{flex:none;display:block}
.mark-bar .mark-square,.mark-card .mark-square,.mark-bar .mark-hole,.mark-card .mark-hole{fill:var(--primary)}
.mark-bar .mark-shield,.mark-card .mark-shield{fill:var(--on-primary)}
.mark-hero .mark-square{fill:var(--hero-fg-12)}.mark-hero .mark-shield{fill:var(--hero-fg)}.mark-hero .mark-hole{fill:var(--hero)}
.mark-footer .mark-square,.mark-footer .mark-hole{fill:var(--footer-accent)}.mark-footer .mark-shield{fill:var(--footer)}
.button{display:inline-flex;align-items:center;justify-content:center;gap:8px;min-height:52px;padding:0 24px;border-radius:999px;font-size:16px;line-height:24px;font-weight:600;letter-spacing:.15px;text-decoration:none;text-align:center}
.button.small{min-height:42px}
.filled{background:var(--primary);color:var(--on-primary)}
.outlined{border:1px solid var(--outline);color:var(--primary)}
.text-button{display:inline-flex;align-items:center;min-height:40px;padding:0 12px;border-radius:999px;color:var(--primary);font-size:14px;line-height:20px;font-weight:500;letter-spacing:.1px;text-decoration:none}
.button:hover,.text-button:hover{box-shadow:inset 0 0 0 100vmax rgba(127,127,127,.12)}
.bar{position:sticky;top:0;z-index:10;background:var(--surface);border-bottom:1px solid var(--outline-variant);padding:0 32px}
.bar-row{display:flex;align-items:center;min-height:67px}
.brand{display:flex;align-items:center;gap:12px;min-width:0;margin-right:auto;color:var(--on-surface);text-decoration:none;font-size:22px;line-height:28px;font-weight:800;letter-spacing:-.2px}
.brand span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.bar nav{display:flex;align-items:center;flex:none}
.bar .filled{margin-left:8px}.bar .wide-only+.text-button:not(.wide-only){margin-left:8px}
main{max-width:62rem;margin:0 auto;padding:1rem 1.25rem;min-height:60vh}
main.home{max-width:none;padding:0}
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
.site-footer{background:var(--footer);color:var(--footer-fg);padding:56px 32px;line-height:1.5}
.site-footer :focus-visible{outline-color:var(--footer-fg)}
.footer-columns{display:flex;flex-wrap:wrap;gap:32px 56px}
.footer-brand{width:280px;max-width:100%}
.footer-columns nav{width:160px}
.footer-name{display:flex;align-items:center;gap:10px;margin:0;font-size:22px;line-height:28px;font-weight:800}
.footer-line{margin:12px 0 0;font-size:14px;line-height:20px;letter-spacing:.25px;color:var(--footer-muted)}
.site-footer h2{margin:0 0 8px;font-size:12px;line-height:16px;font-weight:700;letter-spacing:1.2px;text-transform:uppercase;color:var(--footer-muted)}
.site-footer ul{list-style:none;margin:0;padding:0}
.site-footer li a{display:flex;align-items:center;min-height:36px;color:var(--footer-fg);font-size:14px;line-height:20px;font-weight:500;letter-spacing:.1px;text-decoration:none}
.site-footer li a:hover{text-decoration:underline}
.site-footer hr{border:0;border-top:1px solid var(--footer-line);margin:40px 0 20px}
.footer-small{margin:0 0 4px;font-size:12px;line-height:16px;letter-spacing:.4px;color:var(--footer-muted)}
@media (max-width:959.98px){.wide-only{display:none}}
@media (max-width:599.98px){.bar,.site-footer{padding-left:20px;padding-right:20px}.not-compact{display:none}}
@media (pointer:fine){.button{min-height:44px}.button.small{min-height:34px}.text-button{min-height:32px}.site-footer li a{min-height:28px}}''';

/// What the home page adds to [_style]: its bands, in Material 3's sizes and
/// type scale (in pixels) at the three widths, and the waiting list's form,
/// an outlined text field as the app draws one. Only the home page carries
/// it, so the other pages stay as they are. The yearly prices show when
/// their radio button is chosen (`:has`), in rules of their own: a browser
/// drops a whole selector list for one selector it does not know. A browser
/// without `:has` shows the monthly prices and no toggle.
const String _homeStyle = '''
.hero{padding:112px 32px;background:linear-gradient(to bottom right,var(--hero),var(--hero-deep));color:var(--hero-fg)}
.hero :focus-visible{outline-color:var(--hero-fg)}
.hero-row{display:flex;align-items:center;gap:48px}
.hero-text{flex:3;min-width:0}
.hero-art{flex:2;display:flex;justify-content:center;min-width:0}
.hero-badge{display:inline-flex;align-items:center;gap:8px;margin:0;padding:5px 13px;border:1px solid var(--hero-fg-28);border-radius:999px;background:var(--hero-fg-14);font-size:14px;line-height:20px;font-weight:500;letter-spacing:.1px}
.hero h1{margin:28px 0 0;font-size:57px;line-height:1.08;font-weight:800;letter-spacing:-1.5px}
.hero-lead{max-width:580px;margin:24px 0 0;font-size:22px;line-height:1.5;color:var(--hero-fg-88)}
.hero-actions{display:flex;flex-wrap:wrap;gap:12px 16px;margin:40px 0 0}
.hero-filled{background:var(--hero-fg);color:var(--hero)}
.hero-outlined{border:1px solid var(--hero-fg);color:var(--hero-fg)}
.ring{display:flex;flex:none;align-items:center;justify-content:center;border-radius:50%}
.ring-outer{width:380px;height:380px;background:var(--hero-fg-05)}
.ring-inner{width:290px;height:290px;background:var(--hero-fg-08)}
.band{padding:88px 32px;line-height:1.5}
.band-low{background:var(--surface-low)}
.band-waiting{background:linear-gradient(var(--surface),var(--primary-container))}
.section-heading{margin:0 0 48px;text-align:center}
.section-heading h2{margin:0;font-size:36px;line-height:44px;font-weight:700}
.section-heading p{max-width:640px;margin:12px auto 0;font-size:16px;line-height:1.5;font-weight:500;letter-spacing:.15px;color:var(--on-surface-variant)}
.tiles,.steps,.plan-cards,.plan-features{list-style:none;margin:0;padding:0}
.tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:20px;align-items:start}
.tile{padding:27px;border:1px solid var(--outline-variant);border-radius:20px;background:var(--surface)}
.tile-icon{display:inline-flex;padding:12px;border-radius:14px;background:var(--primary-container);color:var(--on-primary-container)}
.tile h3,.steps h3{margin:20px 0 0;font-size:22px;line-height:28px;font-weight:700}
.tile p,.steps p{margin:8px 0 0;font-size:16px;line-height:1.5;letter-spacing:.5px;color:var(--on-surface-variant)}
.steps{display:grid;grid-template-columns:repeat(3,1fr);gap:32px;text-align:center}
.step-number{display:inline-flex;align-items:center;justify-content:center;width:56px;height:56px;border-radius:50%;background:var(--primary);color:var(--on-primary);font-size:22px;line-height:28px;font-weight:800}
#plans .section-heading{margin-bottom:32px}
.cycle{display:none}
@supports selector(:has(*)){.cycle{display:grid;grid-template-columns:1fr 1fr;width:max-content;max-width:100%;margin:0 auto 40px}}
.cycle input{position:absolute;width:1px;height:1px;margin:0;opacity:0}
.cycle label{display:flex;align-items:center;justify-content:center;min-height:40px;padding:0 12px;border:1px solid var(--outline);font-size:14px;line-height:20px;font-weight:500;letter-spacing:.1px;text-align:center;color:var(--on-surface);cursor:pointer}
.cycle label:first-of-type{border-radius:20px 0 0 20px}
.cycle label:last-of-type{border-left:0;border-radius:0 20px 20px 0}
.cycle input:checked+label{background:var(--secondary-container);color:var(--on-secondary-container)}
.cycle input:focus-visible+label{outline:3px solid var(--primary);outline-offset:2px}
.plan-cards{display:grid;grid-template-columns:repeat(3,1fr);gap:20px}
.plan-card{display:flex;flex-direction:column;padding:27px;border:1px solid var(--outline-variant);border-radius:20px;background:var(--surface)}
.plan-card.popular{padding:26px;border:2px solid var(--primary);background:var(--surface-low);box-shadow:0 16px 47px var(--glow)}
.plan-name{display:flex;flex-wrap:wrap;align-items:center;gap:8px 12px}
.plan-name h3{margin:0;font-size:22px;line-height:28px;font-weight:700}
.plan-badge{padding:4px 10px;border-radius:999px;background:var(--primary);color:var(--on-primary);font-size:12px;line-height:16px;font-weight:600;letter-spacing:.5px}
.plan-tagline{margin:8px 0 0;font-size:14px;line-height:20px;letter-spacing:.25px;color:var(--on-surface-variant)}
.plan-price{display:none;margin:24px 0 0;font-size:16px;line-height:24px;font-weight:500;letter-spacing:.15px;color:var(--on-surface-variant)}
.plan-price[data-cycle=monthly]{display:block}
#plans:has(#cycle-yearly:checked) .plan-price[data-cycle=yearly]{display:block}
#plans:has(#cycle-yearly:checked) .plan-price[data-cycle=monthly]{display:none}
.plan-price [data-price]{display:flex;flex-wrap:wrap;align-items:flex-end;column-gap:6px}
.plan-price .amount{font-size:45px;line-height:1;font-weight:800;color:var(--on-surface)}
.plan-price .per{padding-bottom:4px}
.plan-card hr{width:100%;margin:24px 0;border:0;border-top:1px solid var(--outline-variant)}
.plan-features{margin-bottom:16px}
.plan-features li{display:flex;align-items:flex-start;gap:10px;margin:0 0 12px;font-size:16px;line-height:24px;letter-spacing:.5px}
.plan-features .icon{margin-top:2px;fill:var(--primary)}
.plan-card .button{width:100%;margin-top:auto}
.larger{margin:28px 0 0;text-align:center;font-size:16px;line-height:24px;letter-spacing:.5px;color:var(--on-surface-variant)}
.larger a{display:inline-flex;align-items:center;min-height:40px;padding:0 12px;border-radius:999px;font-size:14px;font-weight:500;letter-spacing:.1px;text-decoration:none}
.larger a:hover{box-shadow:inset 0 0 0 100vmax rgba(127,127,127,.12)}
.waiting-card{max-width:620px;margin:0 auto;padding:31px;border:1px solid var(--outline-variant);border-radius:24px;background:var(--surface);box-shadow:0 16px 47px var(--glow);text-align:center}
.waiting-card .mark{margin:0 auto}
.waiting-card h2{margin:20px 0 0;font-size:28px;line-height:36px;font-weight:700}
.waiting-card p{margin:12px 0 0;font-size:16px;line-height:1.5;letter-spacing:.5px;color:var(--on-surface-variant)}
.waiting-form{margin:28px 0 0;text-align:left}
.waiting-form label{display:block;margin:0 0 4px;font-size:12px;line-height:16px;letter-spacing:.4px;color:var(--on-surface-variant)}
.waiting-form input{display:block;width:100%;min-height:56px;margin:0;padding:0 16px;border:1px solid var(--outline);border-radius:4px;background:transparent;color:var(--on-surface);font:inherit;font-size:16px;line-height:24px;letter-spacing:.5px}
.waiting-form input:focus{outline:2px solid transparent;padding:0 15px;border:2px solid var(--primary)}
.waiting-form input[aria-invalid=true]{padding:0 15px;border:2px solid var(--error)}
.waiting-card .waiting-privacy{margin:8px 0 0;font-size:12px;line-height:16px;letter-spacing:.4px}
.waiting-form .button{width:100%;min-height:48px;margin:16px 0 0;border:0;font-family:inherit;font-size:14px;line-height:20px;font-weight:500;letter-spacing:.1px;cursor:pointer}
.waiting-form .button:disabled{opacity:.6;cursor:default}
.waiting-card .waiting-status{margin:12px 0 0;font-size:14px;line-height:20px;letter-spacing:.25px;color:var(--on-surface)}
.waiting-card .waiting-status:empty{margin:0}
.waiting-card .waiting-status[data-kind=error]{color:var(--error)}
.band-seller{padding-top:56px;padding-bottom:56px}
.seller{max-width:720px;text-align:center}
.seller h2{margin:0;font-size:28px;line-height:36px;font-weight:700}
.seller p{margin:12px 0 0;font-size:16px;line-height:1.5;letter-spacing:.5px;color:var(--on-surface-variant)}
@media (pointer:fine){.cycle label,.larger a{min-height:32px}.waiting-form input{min-height:48px}.waiting-form .button{min-height:40px}}
@media (max-width:959.98px){.hero-art{display:none}.tiles{grid-template-columns:repeat(2,1fr)}}
@media (max-width:599.98px){.hero,.band{padding-left:20px;padding-right:20px}.hero{padding-top:64px;padding-bottom:64px}.band{padding-top:56px;padding-bottom:56px}.hero h1{font-size:36px;letter-spacing:-.5px}.section-heading h2{font-size:28px;line-height:36px}.tiles,.steps,.plan-cards{grid-template-columns:1fr}}''';
