/// What Heimdall is and does, in the public home page's words (UI-45).
///
/// `tool/build_static_pages.dart` writes the web image's static home page at
/// `/` from these, and its `/about` page and the app's About screen link
/// [documentationAddress], [authorAddress] and [supportAddress].
/// Like `plans.dart`, this file stays free of Flutter imports: the tool runs
/// without Flutter.
library;

/// A feature or a step: its title and a sentence or two.
typedef ProductPoint = ({String title, String body});

/// Heimdall in a line, under its name.
const String productLine = 'Identity and sign-in for your apps.';

/// The hero's headline.
const String productHeadline =
    'Sign-in for your apps, without building it yourself.';

/// The hero's paragraph under the headline.
const String productSummary =
    'Accounts, two-factor and Google sign-in, roles and permissions, and the '
    'data-protection tools the law asks for — through one API, managed from '
    'one console.';

/// The hero's badge.
const String inviteOnlyBadge = 'Invite-only for now';

/// The waiting list's notice: the spec's words, verbatim.
const String inviteOnlyNotice =
    "Heimdall is invite-only for now. Leave your email and you'll hear "
    "from us when there's a place.";

/// The call to join the waiting list.
const String joinWaitingListLabel = 'Join the waiting list';

/// The call to read the documentation.
const String readDocumentationLabel = 'Read the documentation';

/// The project's documentation, the public page's one link outside it.
const String documentationAddress =
    'https://docs.artur-rios.tech/heimdall-docs/docs/';

/// The author's site, linked from the About screen and the static `/about`
/// page.
const String authorAddress = 'https://www.artur-rios.tech';

/// Where the project can be supported, linked as the author's site is.
const String supportAddress = 'https://www.artur-rios.tech/support';

const String featuresHeading = 'Everything sign-in needs';

const String featuresSummary =
    'One service for every app you build, so none of them has to build '
    'sign-in again.';

/// What Heimdall does, in the order the page shows it.
const List<ProductPoint> productFeatures = <ProductPoint>[
  (
    title: 'Sign-in done right',
    body:
        'Passwords, two-factor codes, Google sign-in and email verification, '
        'with lockouts, resets and tokens already handled.',
  ),
  (
    title: 'A scope for each app',
    body:
        'Each app gets its own users, roles and registration rules: open, '
        'invite-only or closed.',
  ),
  (
    title: 'Permissions in the token',
    body:
        'Define permissions per scope and they arrive as claims in the JWT '
        'your app already reads.',
  ),
  (
    title: 'People and applications',
    body:
        'Manage people, owners and machine-to-machine applications from one '
        'console.',
  ),
  (
    title: 'Data protection built in',
    body:
        'Export, erasure, processing restriction and retention, ready for '
        'LGPD and GDPR requests.',
  ),
  (
    title: 'A complete audit trail',
    body:
        'Every change is recorded with who made it and when, and the record '
        "can't be rewritten.",
  ),
];

const String howItWorksHeading = 'How it works';

const String howItWorksSummary =
    'From invitation to signed-in users in three steps.';

/// How a customer gets going, in order.
const List<ProductPoint> howItWorksSteps = <ProductPoint>[
  (
    title: 'Get a scope',
    body:
        'Once invited, you own a scope for your app, with its own users and '
        'rules.',
  ),
  (
    title: 'Connect your app',
    body:
        "Your app signs people in through Heimdall's API and reads who they "
        'are from a standard JWT.',
  ),
  (
    title: 'Manage everyone here',
    body:
        'Invite people, set roles and answer data requests from this console.',
  ),
];

/// The plans' heading on the public page.
const String plansHeading = 'Simple plans';

/// The heading of the waiting list's card.
const String waitingListHeading = 'Get your invitation';

/// The labels of the static pages' links: their top bar's and their
/// footer's.
const String plansLinkLabel = 'Plans';

const String documentationLinkLabel = 'Documentation';

const String signInLabel = 'Sign in';

/// The footer's columns' titles, and the links that are not one of the
/// static pages' titles.
const String footerProductTitle = 'Product';

const String footerLegalTitle = 'Legal';

const String footerAccountTitle = 'Account';

const String pricingLinkLabel = 'Pricing';

const String termsAndPoliciesLinkLabel = 'Terms and policies';

const String privacyNoticeLinkLabel = 'Privacy notice';

const String termsOfServiceLinkLabel = 'Terms of service';

const String refundPolicyLinkLabel = 'Refund policy';

const String aboutLinkLabel = 'About';

/// The address the legal texts publish for questions, complaints and
/// refunds: the controller's contact in the privacy notice.
const String contactEmail = 'arturdev@duck.com';
