import 'dart:convert';

import 'package:bifrost_ui/static.dart';
import 'package:heimdall_ui/features/plans/domain/plan.dart'
    show priceCurrencyNote;
import 'package:heimdall_ui/features/privacy/domain/privacy_notice.dart';
import 'package:heimdall_ui/features/welcome/domain/plans.dart';
import 'package:heimdall_ui/features/welcome/domain/product.dart';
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

/// Where the Flutter build serves the Geist faces `bifrost_ui` bundles (the
/// folder of its `fonts/`), under the web root. The pages load them from
/// there, as the app does; a page never depends on them, as the system's fonts
/// stand behind them in `--bf-font-sans`.
const String geistFontFolder = 'assets/packages/bifrost_ui/fonts';

/// The Geist faces by weight, as the files of [geistFontFolder] are named.
const Map<int, String> geistFaces = <int, String>{
  400: 'Geist-Regular.ttf',
  500: 'Geist-Medium.ttf',
  600: 'Geist-SemiBold.ttf',
  700: 'Geist-Bold.ttf',
  800: 'Geist-ExtraBold.ttf',
};

/// Where the web image serves the Roboto Flutter copies when the build is told
/// not to use its CDN (`--no-web-resources-cdn`, as the Dockerfile builds).
/// The pages no longer draw in it (they use Geist); the Dockerfile still
/// checks that it is there.
const String bundledRobotoPath = 'assets/fonts/fallback/Roboto-Regular.ttf';

/// One page: its file, the path it is served at, its title and description.
typedef _Page = ({String file, String path, String title, String description});

/// The home page, at `/`: what Heimdall is and does, how it works, its plans
/// and the waiting list's form, then who sells it.
/// Every page's top bar links it from the brand, and its bands from
/// **Plans** and **Request access**.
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
      'applications offered and billed by Artur Rios.',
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
      'made by us through Moneta, our billing system.',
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
/// so. It names the seller and the billing system as the terms do, and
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
/// wording and limits, and an empty slot for each price; its script
/// ([pricingScriptPath]) fills the slots with the prices `GET /api/plans` on
/// [apiBaseUrl] gives, and leaves them empty when it gives none or does not
/// answer.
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

/// Heimdall's mark, [size] pixels square, drawn exactly as `web/favicon.svg`
/// draws it: a near-black rounded tile and two open arcs, a blue and a white
/// one, stroked with round caps, in both colour schemes. The shapes and what
/// they are drawn by are attributes, as in the favicon, and no rule of the
/// stylesheet repaints them (a test holds the two equal). [kind] names where
/// it stands (`bar`, `hero`, `card` or `footer`). Hidden from assistive
/// technology: the name is always beside it, or it is decoration.
String _mark(String kind, int size) =>
    '<svg class="mark mark-$kind" viewBox="0 0 64 64" width="$size" '
    'height="$size" aria-hidden="true" focusable="false">'
    '<rect class="mark-tile" width="64" height="64" rx="14" fill="#0a0a0a"/>'
    '<path class="mark-arc-outer" d="M12 42 A20 20 0 0 1 52 42" fill="none" '
    'stroke="#62b0ff" stroke-width="6" stroke-linecap="round" '
    'stroke-linejoin="round"/>'
    '<path class="mark-arc-inner" d="M23 42 A9 9 0 0 1 41 42" fill="none" '
    'stroke="#ffffff" stroke-width="6" stroke-linecap="round" '
    'stroke-linejoin="round"/></svg>';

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
<p class="hero-badge">${_icon(markEmailUnreadOutlinedIcon, 16)}<span>${text(accessBadge)}</span></p>
<h1 id="top-heading">${text(productHeadline)}</h1>
<p class="hero-lead">${text(productSummary)}</p>
<p class="hero-actions">${_link('#get-started', requestAccessLabel, className: 'button hero-filled')}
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
<p class="larger" data-price-note hidden>${text(priceCurrencyNote)}</p>
<p class="larger">${text(largerNeedsQuestion(scopes: largest.scopes, users: largest.users))} ${_link(largerNeedsContact.toString(), contactUsLabel)}</p>
</div>
</section>
<section id="get-started" class="band band-waiting" aria-labelledby="get-started-heading">
<div class="wrap">
<div class="waiting-card">
${_mark('card', 56)}
<h2 id="get-started-heading">${text(requestAccessHeading)}</h2>
<p>${text(accessNotice)}</p>
<form id="$waitingListFormId" class="waiting-form" novalidate hidden>
<label for="waiting-list-email">Email</label>
<input id="waiting-list-email" name="email" type="email" autocomplete="email" required aria-describedby="waiting-list-privacy waiting-list-status">
<p id="waiting-list-privacy" class="waiting-privacy">We use your address only to set up your access, and keep it as the ${_link(_privacy.path, 'privacy notice')} says.</p>
<button type="submit" class="button filled">${text(requestAccessLabel)}</button>
<p id="waiting-list-status" class="waiting-status" role="status" aria-live="polite"></p>
</form>
<noscript><p class="waiting-note">Turn on JavaScript to send the form, or write to ${_link('mailto:$contactEmail', contactEmail)} to request access.</p></noscript>
</div>
</div>
</section>
<section id="seller" class="band band-seller" aria-labelledby="seller-heading">
<div class="wrap seller">
<h2 id="seller-heading">Who sells Heimdall</h2>
<p>Heimdall is an identity service for applications, offered by Artur Rios.
We sell you the subscription and bill it through Moneta, our own billing
system; Stripe processes your card payment for us. See the ${_link(_terms.path, 'terms of service')} and the
${_link(_refunds.path, 'refund policy')}.</p>
<p>Questions, or anything about your data or a refund:
${_link('mailto:$contactEmail', contactEmail)}</p>
</div>
</section>''';
}

/// A plan's card on the home page: its name (and the popular plan's badge), tagline, monthly and yearly price
/// (the stylesheet shows the chosen one; [pricingScriptPath] puts in the
/// API's),
/// its features, and the way to the access form.
String _homePlanCard(PricingPlan plan) {
  final code = _attribute.convert(plan.code);

  String price(String cycle) =>
      '<p class="plan-price" data-cycle="$cycle">'
      '${_priceSlot(plan, cycle)}</p>';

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
    '#get-started',
    requestAccessLabel,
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

/// [plan]'s price slot for [cycle] (`monthly` or `yearly`), empty:
/// [pricingScriptPath] fills it with the API's prices, which are Moneta's.
/// The pages hold no price of their own, so none can differ from what the
/// customer is charged (FR-CA-18); without the script or an answer the card
/// shows its limits alone.
String _priceSlot(PricingPlan plan, String cycle) =>
    '<span data-price="${_attribute.convert(plan.code)}.$cycle"></span>';

String _legalBody() {
  String item(_Page page, String about) =>
      '<li><a href="${page.path}">${page.title}</a> — $about</li>';

  return '''
<h1>${_legal.title}</h1>
<p class="lead">The terms Heimdall is offered on, how it handles personal data,
and how a payment is refunded. Heimdall is offered and billed by Artur Rios,
through Moneta, our own billing system.</p>
<ul class="links">
${item(_terms, 'what you agree to as a customer: plans and payment, limits, your data, and ending.')}
${item(_privacy, 'what is held about you, why, for how long, and what you can make it do.')}
${item(_refunds, 'a full refund asked for within 14 days, and how to ask.')}
${item(_pricing, 'the plans, their limits and their prices.')}
</ul>''';
}

/// The About page's text: the product in the home page's words, the seller and
/// the billing system as the home page names them, the contact address,
/// and the links the app's About screen gives.
String _aboutBody() =>
    '''
<h1>About Heimdall</h1>
<p class="lead">${_text.convert(productHeadline)} ${_text.convert(productSummary)}</p>
<h2>Who makes and sells it</h2>
<p>Heimdall is an identity service for applications, offered by Artur Rios
(${_link(authorAddress, _withoutScheme(authorAddress))}). We sell you the
subscription and bill it through Moneta, our own billing system; Stripe
processes your card payment for us.</p>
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
<p data-price-note hidden>${_text.convert(priceCurrencyNote)}</p>
<p>Need more than ${largest.scopes} scopes or ${groupThousands(largest.users)} users?
<a href="$contact">Contact us</a></p>
<p class="note">We sell the subscription and bill it through Moneta, our own billing system; Stripe processes your card payment. See the
<a href="${_terms.path}">terms of service</a> and the
<a href="${_refunds.path}">refund policy</a>.</p>''';
}

String _planCard(PricingPlan plan) {
  final code = _attribute.convert(plan.code);

  String price(String cycle, String label) =>
      '<div><dt>$label</dt><dd>${_priceSlot(plan, cycle)}</dd></div>';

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
${_link('$home#get-started', requestAccessLabel, className: 'button filled small not-compact')}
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
<p class="footer-small">Heimdall is offered and billed by Artur Rios, through Moneta.</p>
</div>
</footer>
</body>
</html>
''';
}

/// The pages' one stylesheet, inline: the Content-Security-Policy allows
/// inline styles and nothing from another origin. It is the design system's
/// own (`bifrostCss`, with Heimdall's accent from `bifrostAccentCss`), whose
/// `--bf-*` variables hold every colour, size and type style the rules below
/// use; none is typed here. The pages follow the system's scheme
/// (`prefers-color-scheme`, which the design system's CSS switches on) and
/// have no switch of their own.
///
/// The text is Geist, from [geistFontFolder] where the Flutter build puts it,
/// with the system's fonts behind it, so a page never waits on the font
/// (`font-display: swap`). Page insets follow the app's window classes:
/// compact below 600 pixels, medium below 960, expanded from there, and at
/// most 1120 pixels of content. With a mouse, controls are the design
/// system's 44 pixels, not its touch 48.
final String _style =
    '''
$bifrostCss
${bifrostAccentCss['heimdall']}
:root{color-scheme:light dark}
${[for (final face in geistFaces.entries) '@font-face{font-family:"Geist";src:url(/$geistFontFolder/${face.value}) format("truetype");font-weight:${face.key};font-display:swap}'].join('\n')}
*{box-sizing:border-box}
@media (prefers-reduced-motion:no-preference){html{scroll-behavior:smooth}}
body{margin:0;font:var(--bf-type-body-weight) var(--bf-type-body-size)/var(--bf-type-body-height) var(--bf-font-sans);letter-spacing:var(--bf-type-body-tracking);color:var(--bf-text);background:var(--bf-background)}
a{color:var(--bf-accent)}
:focus-visible{outline:var(--bf-focus-ring);outline-offset:var(--bf-size-focus-offset)}
[id]{scroll-margin-top:calc(var(--bf-size-control-touch) + var(--bf-space-32))}
.skip{position:absolute;left:-999px;z-index:20}.skip:focus{left:var(--bf-space-16);top:var(--bf-space-16);background:var(--bf-background);padding:var(--bf-space-8)}
.wrap{max-width:1120px;margin:0 auto}
.icon{fill:currentColor;flex:none}
.mark{flex:none;display:block}
.button{display:inline-flex;align-items:center;justify-content:center;gap:var(--bf-space-8);min-height:var(--bf-size-control-touch);padding:0 var(--bf-space-24);border-radius:var(--bf-radius-pill);font:var(--bf-type-button-weight) var(--bf-type-button-size)/var(--bf-type-button-height) var(--bf-font-sans);letter-spacing:var(--bf-type-button-tracking);text-decoration:none;text-align:center}
.button.small{min-height:var(--bf-size-control-small)}
.filled{background:var(--bf-accent);color:var(--bf-on-accent)}
.outlined{border:1px solid var(--bf-field-border);color:var(--bf-accent)}
.text-button{display:inline-flex;align-items:center;min-height:var(--bf-size-control-touch);padding:0 var(--bf-space-12);border-radius:var(--bf-radius-pill);color:var(--bf-accent);font:var(--bf-type-button-weight) var(--bf-type-button-size)/var(--bf-type-button-height) var(--bf-font-sans);letter-spacing:var(--bf-type-button-tracking);text-decoration:none}
.button:hover,.text-button:hover{box-shadow:inset 0 0 0 100vmax color-mix(in srgb,currentColor 10%,transparent)}
.bar{position:sticky;top:0;z-index:10;background:var(--bf-background);border-bottom:1px solid var(--bf-border);padding:0 var(--bf-size-page-inset-expanded)}
.bar-row{display:flex;align-items:center;min-height:calc(var(--bf-size-control-touch) + var(--bf-space-16))}
.brand{display:flex;align-items:center;gap:var(--bf-space-12);min-width:0;margin-right:auto;color:var(--bf-text);text-decoration:none;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.brand span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.bar nav{display:flex;align-items:center;flex:none}
.bar .filled{margin-left:var(--bf-space-8)}.bar .wide-only+.text-button:not(.wide-only){margin-left:var(--bf-space-8)}
main{max-width:var(--bf-size-reading-max);margin:0 auto;padding:var(--bf-space-24) var(--bf-size-page-inset-expanded);min-height:60vh}
main.home{max-width:none;padding:0}
article{max-width:47.5rem}
main h1{margin:var(--bf-space-24) 0 var(--bf-space-16);font-size:var(--bf-type-display-size-medium);line-height:var(--bf-type-display-height-medium);font-weight:var(--bf-type-display-weight);letter-spacing:var(--bf-type-display-tracking)}
main h2{margin:var(--bf-space-32) 0 var(--bf-space-8);font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
main h3{margin:var(--bf-space-24) 0 var(--bf-space-8);font-size:var(--bf-type-title-size);line-height:var(--bf-type-title-height);font-weight:var(--bf-type-title-weight);letter-spacing:var(--bf-type-title-tracking)}
table{border-collapse:collapse;margin:var(--bf-space-16) 0}
th,td{border:1px solid var(--bf-border);padding:var(--bf-space-8) var(--bf-space-12);text-align:left;vertical-align:top}
th{background:var(--bf-raised)}
blockquote{margin:var(--bf-space-16) 0;padding:var(--bf-space-4) var(--bf-space-16);border-left:4px solid var(--bf-border);color:var(--bf-muted)}
.lead,.note{color:var(--bf-muted)}
.links li{margin-bottom:var(--bf-space-8)}
.plans{display:grid;gap:var(--bf-space-20);grid-template-columns:repeat(auto-fit,minmax(16rem,1fr));margin:var(--bf-space-32) 0}
.plan{background:var(--bf-surface);border:1px solid var(--bf-border);border-radius:var(--bf-radius-card);padding:var(--bf-space-24)}
.plan.popular{padding:calc(var(--bf-space-24) - 1px);border:2px solid var(--bf-accent)}
main .plan h2{margin:0}
.badge{display:inline-block;margin:var(--bf-space-8) 0 0;padding:var(--bf-space-4) var(--bf-space-12);border-radius:var(--bf-radius-pill);background:var(--bf-accent);color:var(--bf-on-accent);font-size:var(--bf-type-label-size);line-height:var(--bf-type-label-height);font-weight:var(--bf-type-label-weight);letter-spacing:var(--bf-type-label-tracking)}
.prices div{display:flex;justify-content:space-between;gap:var(--bf-space-16);border-top:1px solid var(--bf-border);padding:var(--bf-space-8) 0}
.prices dd{margin:0;font-weight:var(--bf-type-body-strong-weight);text-align:right}
.site-footer{background:var(--bf-inverse);color:var(--bf-on-inverse);padding:var(--bf-space-56) var(--bf-size-page-inset-expanded)}
.site-footer :focus-visible{outline-color:var(--bf-on-inverse)}
.footer-columns{display:flex;flex-wrap:wrap;gap:var(--bf-space-32) var(--bf-space-56)}
.footer-brand{width:280px;max-width:100%}
.footer-columns nav{width:160px}
.footer-name{display:flex;align-items:center;gap:var(--bf-space-12);margin:0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.footer-line{margin:var(--bf-space-12) 0 0;font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height)}
.site-footer h2{margin:0 0 var(--bf-space-8);font-size:var(--bf-type-label-size);line-height:var(--bf-type-label-height);font-weight:var(--bf-type-label-weight);letter-spacing:var(--bf-type-label-tracking)}
.site-footer ul{list-style:none;margin:0;padding:0}
.site-footer li a{display:flex;align-items:center;min-height:var(--bf-size-control-small);color:var(--bf-on-inverse);font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height);font-weight:var(--bf-type-body-strong-weight);text-decoration:none}
.site-footer li a:hover{text-decoration:underline}
.site-footer hr{border:0;border-top:1px solid color-mix(in srgb,var(--bf-on-inverse) 20%,transparent);margin:var(--bf-space-40) 0 var(--bf-space-20)}
.footer-small{margin:0 0 var(--bf-space-4);font-size:var(--bf-type-label-size);line-height:var(--bf-type-label-height)}
@media (pointer:fine){.button{min-height:var(--bf-size-control)}.button.small{min-height:var(--bf-size-control-small)}.text-button{min-height:var(--bf-size-control)}.site-footer li a{min-height:var(--bf-size-control-small)}}
@media (max-width:959.98px){.wide-only{display:none}.bar,.site-footer{padding-left:var(--bf-size-page-inset-medium);padding-right:var(--bf-size-page-inset-medium)}main{padding-left:var(--bf-size-page-inset-medium);padding-right:var(--bf-size-page-inset-medium)}}
@media (max-width:599.98px){.bar,.site-footer,main{padding-left:var(--bf-size-page-inset-compact);padding-right:var(--bf-size-page-inset-compact)}main.home{padding-left:0;padding-right:0}.not-compact{display:none}main h1{font-size:var(--bf-type-display-size-compact);line-height:var(--bf-type-display-height-compact)}}''';

/// What the home page adds to [_style]: its bands, in the design system's
/// type scale, spacing and radii, and the waiting list's form, a bordered
/// field as the app draws one. Only the home page carries it, so the other
/// pages stay as they are. The hero is the accent with the system's text on
/// it (`--bf-on-accent`), the footer's inverse is the system's too. Section
/// headings and the content under them start at the same edge. The yearly
/// prices show when their radio button is chosen (`:has`), in rules of their
/// own: a browser drops a whole selector list for one selector it does not
/// know. A browser without `:has` shows the monthly prices and no toggle.
const String _homeStyle = '''
.hero{padding:calc(var(--bf-space-56) * 2) var(--bf-size-page-inset-expanded);background:var(--bf-accent);color:var(--bf-on-accent)}
.hero :focus-visible{outline-color:var(--bf-on-accent)}
.hero-row{display:flex;align-items:center;gap:var(--bf-space-56)}
.hero-text{flex:3;min-width:0}
.hero-art{flex:2;display:flex;justify-content:center;min-width:0}
.hero-badge{display:inline-flex;align-items:center;gap:var(--bf-space-8);margin:0;padding:var(--bf-space-4) var(--bf-space-12);border:1px solid var(--bf-on-accent);border-radius:var(--bf-radius-pill);font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height);font-weight:var(--bf-type-body-strong-weight)}
.hero h1{margin:var(--bf-space-24) 0 0;font-size:var(--bf-type-display-size);line-height:var(--bf-type-display-height);font-weight:var(--bf-type-display-weight);letter-spacing:var(--bf-type-display-tracking)}
.hero-lead{max-width:580px;margin:var(--bf-space-24) 0 0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height)}
.hero-actions{display:flex;flex-wrap:wrap;gap:var(--bf-space-12) var(--bf-space-16);margin:var(--bf-space-40) 0 0}
.hero-filled{background:var(--bf-on-accent);color:var(--bf-accent)}
.hero-outlined{border:1px solid var(--bf-on-accent);color:var(--bf-on-accent)}
.ring{display:flex;flex:none;align-items:center;justify-content:center;border-radius:50%}
.ring-outer{width:380px;height:380px;background:color-mix(in srgb,var(--bf-on-accent) 8%,transparent)}
.ring-inner{width:290px;height:290px;background:color-mix(in srgb,var(--bf-on-accent) 10%,transparent)}
.band{padding:calc(var(--bf-space-56) + var(--bf-space-32)) var(--bf-size-page-inset-expanded)}
.band-low,.band-waiting{background:var(--bf-raised)}
.section-heading{margin:0 0 var(--bf-space-40)}
.section-heading h2{margin:0;font-size:var(--bf-type-display-size-medium);line-height:var(--bf-type-display-height-medium);font-weight:var(--bf-type-display-weight);letter-spacing:var(--bf-type-display-tracking)}
.section-heading p{max-width:640px;margin:var(--bf-space-12) 0 0;color:var(--bf-muted)}
.tiles,.steps,.plan-cards,.plan-features{list-style:none;margin:0;padding:0}
.tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:var(--bf-space-20);align-items:start}
.tile{padding:var(--bf-space-24);border:1px solid var(--bf-border);border-radius:var(--bf-radius-card);background:var(--bf-surface)}
.tile-icon{display:inline-flex;padding:var(--bf-space-12);border-radius:var(--bf-radius-field);background:var(--bf-accent-tint);color:var(--bf-accent)}
.tile h3,.steps h3{margin:var(--bf-space-20) 0 0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.tile p,.steps p{margin:var(--bf-space-8) 0 0;color:var(--bf-muted)}
.steps{display:grid;grid-template-columns:repeat(3,1fr);gap:var(--bf-space-32)}
.step-number{display:inline-flex;align-items:center;justify-content:center;width:var(--bf-space-56);height:var(--bf-space-56);border-radius:50%;background:var(--bf-accent);color:var(--bf-on-accent);font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight)}
#plans .section-heading{margin-bottom:var(--bf-space-32)}
.cycle{display:none}
@supports selector(:has(*)){.cycle{display:grid;grid-template-columns:1fr 1fr;width:max-content;max-width:100%;margin:0 0 var(--bf-space-32)}}
.cycle input{position:absolute;width:1px;height:1px;margin:0;opacity:0}
.cycle label{display:flex;align-items:center;justify-content:center;min-height:var(--bf-size-control-touch);padding:0 var(--bf-space-16);border:1px solid var(--bf-field-border);background:var(--bf-background);font-size:var(--bf-type-button-size);line-height:var(--bf-type-button-height);font-weight:var(--bf-type-button-weight);text-align:center;color:var(--bf-text);cursor:pointer}
.cycle label:first-of-type{border-radius:var(--bf-radius-pill) 0 0 var(--bf-radius-pill)}
.cycle label:last-of-type{border-left:0;border-radius:0 var(--bf-radius-pill) var(--bf-radius-pill) 0}
.cycle input:checked+label{background:var(--bf-accent);border-color:var(--bf-accent);color:var(--bf-on-accent)}
.cycle input:focus-visible+label{outline:var(--bf-focus-ring);outline-offset:var(--bf-size-focus-offset)}
.plan-cards{display:grid;grid-template-columns:repeat(3,1fr);gap:var(--bf-space-20)}
.plan-card{display:flex;flex-direction:column;padding:var(--bf-space-24);border:1px solid var(--bf-border);border-radius:var(--bf-radius-card);background:var(--bf-surface)}
.plan-card.popular{padding:calc(var(--bf-space-24) - 1px);border:2px solid var(--bf-accent);background:var(--bf-raised);box-shadow:var(--bf-shadow-1)}
.plan-name{display:flex;flex-wrap:wrap;align-items:center;gap:var(--bf-space-8) var(--bf-space-12)}
.plan-name h3{margin:0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.plan-badge{padding:var(--bf-space-4) var(--bf-space-12);border-radius:var(--bf-radius-pill);background:var(--bf-accent);color:var(--bf-on-accent);font-size:var(--bf-type-label-size);line-height:var(--bf-type-label-height);font-weight:var(--bf-type-label-weight);letter-spacing:var(--bf-type-label-tracking)}
.plan-tagline{margin:var(--bf-space-8) 0 0;font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height);color:var(--bf-muted)}
.plan-price{display:none;margin:var(--bf-space-24) 0 0;font-weight:var(--bf-type-body-strong-weight);color:var(--bf-muted)}
.plan-price[data-cycle=monthly]{display:block}
#plans:has(#cycle-yearly:checked) .plan-price[data-cycle=yearly]{display:block}
#plans:has(#cycle-yearly:checked) .plan-price[data-cycle=monthly]{display:none}
.plan-price [data-price]{display:flex;flex-wrap:wrap;align-items:flex-end;column-gap:var(--bf-space-8)}
.plan-price .amount{font-size:var(--bf-type-display-size-medium);line-height:1;font-weight:var(--bf-type-display-weight);letter-spacing:var(--bf-type-display-tracking);color:var(--bf-text)}
.plan-price .amount.multi{font-size:var(--bf-type-display-size-compact)}
.plan-price .per{padding-bottom:var(--bf-space-4)}
.plan-card hr{width:100%;margin:var(--bf-space-24) 0;border:0;border-top:1px solid var(--bf-border)}
.plan-features{margin-bottom:var(--bf-space-16)}
.plan-features li{display:flex;align-items:flex-start;gap:var(--bf-space-12);margin:0 0 var(--bf-space-12)}
.plan-features .icon{margin-top:var(--bf-space-4);fill:var(--bf-accent)}
.plan-card .button{width:100%;margin-top:auto}
.larger{margin:var(--bf-space-24) 0 0;color:var(--bf-muted)}
.larger a{display:inline-flex;align-items:center;min-height:var(--bf-size-control-touch);padding:0 var(--bf-space-12);border-radius:var(--bf-radius-pill);font-weight:var(--bf-type-button-weight);text-decoration:none}
.larger a:hover{box-shadow:inset 0 0 0 100vmax color-mix(in srgb,currentColor 10%,transparent)}
.waiting-card{max-width:var(--bf-size-form-max);padding:var(--bf-space-32);border:1px solid var(--bf-border);border-radius:var(--bf-radius-card);background:var(--bf-surface);box-shadow:var(--bf-shadow-1)}
.waiting-card h2{margin:var(--bf-space-20) 0 0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.waiting-card p{margin:var(--bf-space-12) 0 0;color:var(--bf-muted)}
.waiting-form{margin:var(--bf-space-24) 0 0}
.waiting-form label{display:block;margin:0 0 var(--bf-space-4);font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height);font-weight:var(--bf-type-body-strong-weight);color:var(--bf-text)}
.waiting-form input{display:block;width:100%;min-height:var(--bf-size-control-touch);margin:0;padding:0 var(--bf-space-16);border:1px solid var(--bf-field-border);border-radius:var(--bf-radius-field);background:var(--bf-background);color:var(--bf-text);font:inherit}
.waiting-form input:focus{outline:2px solid transparent;padding:0 calc(var(--bf-space-16) - 1px);border:2px solid var(--bf-accent)}
.waiting-form input[aria-invalid=true]{padding:0 calc(var(--bf-space-16) - 1px);border:2px solid var(--bf-error)}
.waiting-card .waiting-privacy{margin:var(--bf-space-8) 0 0;font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height)}
.waiting-form .button{width:100%;margin:var(--bf-space-16) 0 0;border:0;cursor:pointer}
.waiting-form .button:disabled{opacity:.6;cursor:default}
.waiting-card .waiting-status{margin:var(--bf-space-12) 0 0;font-size:var(--bf-type-small-size);line-height:var(--bf-type-small-height);color:var(--bf-text)}
.waiting-card .waiting-status:empty{margin:0}
.waiting-card .waiting-status[data-kind=error]{color:var(--bf-error)}
.band-seller{padding-top:var(--bf-space-56);padding-bottom:var(--bf-space-56)}
.seller h2{margin:0;font-size:var(--bf-type-headline-size);line-height:var(--bf-type-headline-height);font-weight:var(--bf-type-headline-weight);letter-spacing:var(--bf-type-headline-tracking)}
.seller p{max-width:720px;margin:var(--bf-space-12) 0 0;color:var(--bf-muted)}
@media (pointer:fine){.cycle label,.larger a,.waiting-form input,.waiting-form .button{min-height:var(--bf-size-control)}}
@media (max-width:959.98px){.hero,.band{padding-left:var(--bf-size-page-inset-medium);padding-right:var(--bf-size-page-inset-medium)}.hero-art{display:none}.tiles{grid-template-columns:repeat(2,1fr)}.hero h1{font-size:var(--bf-type-display-size-medium);line-height:var(--bf-type-display-height-medium)}}
@media (max-width:599.98px){.hero,.band{padding-left:var(--bf-size-page-inset-compact);padding-right:var(--bf-size-page-inset-compact)}.hero{padding-top:calc(var(--bf-space-56) + var(--bf-space-8));padding-bottom:calc(var(--bf-space-56) + var(--bf-space-8))}.band{padding-top:var(--bf-space-56);padding-bottom:var(--bf-space-56)}.hero h1{font-size:var(--bf-type-display-size-compact);line-height:var(--bf-type-display-height-compact)}.section-heading h2{font-size:var(--bf-type-display-size-compact);line-height:var(--bf-type-display-height-compact)}.tiles,.steps,.plan-cards{grid-template-columns:1fr}}''';
