import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/widgets/page_title.dart';
import '../../about/presentation/about_screen.dart' show documentationUrl;
import '../domain/plans.dart';
import '../domain/product.dart' as product;
import 'welcome_layout.dart';
import 'welcome_pricing.dart';
import 'welcome_sections.dart';

/// UI-45: Heimdall's public face — what it is and does, its plans, and the
/// waiting list, since Heimdall takes customers by invitation for now.
///
/// Public, at `/welcome`: where a signed-out visitor to the web build lands,
/// and still open to someone signed in. The documentation is its one link
/// outside the application; on the web its footer also links the static
/// `/pricing` and `/legal` pages served beside it.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({this.openLink = launchUrl, this.publicPages, super.key});

  // The page's words live in `../domain/product.dart`, which the static home
  // page is written from too.
  static const String headline = product.productHeadline;
  static const String featuresHeading = product.featuresHeading;
  static const String howItWorksHeading = product.howItWorksHeading;
  static const String pricingHeading = product.plansHeading;
  static const String inviteOnlyNotice = product.inviteOnlyNotice;

  static const Key heroJoinKey = Key('welcome.hero.join');
  static const Key heroDocsKey = Key('welcome.hero.docs');
  static const Key navDocsKey = Key('welcome.nav.docs');
  static const Key navSignInKey = Key('welcome.nav.signIn');
  static const Key navJoinKey = Key('welcome.nav.join');
  static const Key footerKey = Key('welcome.footer');

  /// The card of the plan named [name].
  static Key planCardKey(String name) => WelcomePricing.cardKey(name);

  /// The join button of the plan named [name].
  static Key planJoinKey(String name) => WelcomePricing.joinKey(name);

  /// Opens a link outside the application.
  final Future<bool> Function(
    Uri uri, {
    LaunchMode mode,
    String? webOnlyWindowName,
  })
  openLink;

  /// The address the static pricing and legal pages are served beside; `null`
  /// takes the page's own on the web. Elsewhere there is no server beside
  /// the app, so the footer leaves those links out.
  final Uri? publicPages;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final GlobalKey _pricing = GlobalKey();
  final GlobalKey _waitingList = GlobalKey();

  void _open(Uri url) =>
      unawaited(widget.openLink(url, mode: LaunchMode.externalApplication));

  void _openDocs() => _open(documentationUrl);

  Uri? get _site => widget.publicPages ?? (kIsWeb ? Uri.base : null);

  /// Loads the static page at [path] in place of the app: a shared address
  /// such as `/pricing` shows that page, not an app screen.
  void _load(Uri site, String path) => unawaited(
    widget.openLink(
      site.resolve(path),
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: '_self',
    ),
  );

  void _scrollTo(GlobalKey section) {
    if (section.currentContext case final BuildContext target) {
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
        ),
      );
    }
  }

  void _join() => _scrollTo(_waitingList);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final site = _site;

    return PageTitle(
      title: 'Heimdall',
      child: Scaffold(
        backgroundColor: scheme.surface,
        appBar: WelcomeTopBar(
          onPlans: () => _scrollTo(_pricing),
          onDocs: _openDocs,
          onSignIn: () => context.go('/login'),
          onJoin: _join,
          docsKey: WelcomeScreen.navDocsKey,
          signInKey: WelcomeScreen.navSignInKey,
          joinKey: WelcomeScreen.navJoinKey,
        ),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WelcomeHero(
                headline: WelcomeScreen.headline,
                onJoin: _join,
                onDocs: _openDocs,
                joinKey: WelcomeScreen.heroJoinKey,
                docsKey: WelcomeScreen.heroDocsKey,
              ),
              const WelcomeBand(
                child: WelcomeFeatures(heading: WelcomeScreen.featuresHeading),
              ),
              WelcomeBand(
                color: scheme.surfaceContainerLow,
                child: const WelcomeHowItWorks(
                  heading: WelcomeScreen.howItWorksHeading,
                ),
              ),
              WelcomeBand(
                key: _pricing,
                child: WelcomePricing(
                  heading: WelcomeScreen.pricingHeading,
                  onJoin: _join,
                  onContact: () => _open(largerNeedsContact),
                ),
              ),
              WelcomeBand(
                key: _waitingList,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[scheme.surface, scheme.primaryContainer],
                ),
                child: const WelcomeWaitingList(
                  notice: WelcomeScreen.inviteOnlyNotice,
                ),
              ),
              WelcomeFooter(
                key: WelcomeScreen.footerKey,
                columns: <(String, List<WelcomeFooterLink>)>[
                  (
                    'Product',
                    <WelcomeFooterLink>[
                      ('Plans', () => _scrollTo(_pricing)),
                      if (site != null)
                        ('Pricing', () => _load(site, '/pricing')),
                      ('Documentation', _openDocs),
                    ],
                  ),
                  (
                    'Legal',
                    <WelcomeFooterLink>[
                      if (site != null)
                        ('Terms and policies', () => _load(site, '/legal')),
                      ('Privacy notice', () => context.push('/privacy')),
                      ('Terms of service', () => context.push('/terms')),
                      ('Refund policy', () => context.push('/refunds')),
                    ],
                  ),
                  (
                    'Account',
                    <WelcomeFooterLink>[
                      ('Sign in', () => context.go('/login')),
                      ('About', () => context.push('/about')),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
