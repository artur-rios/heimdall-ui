# Changelog

All notable changes to Heimdall UI are recorded in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

This release builds on the `bifrost_ui` package from the Bifrost repository, our design system; the web image's
build checks that Bifrost's Geist fonts are bundled.

### Added

- A new logo, the bridge mark, and the icons generated from it for every platform: the web favicon (SVG and PNG),
  the installable web app's icons, maskable ones included, an Apple touch icon, an Android adaptive icon with a
  monochrome layer for themed icons, the Windows icon, and a window icon for the Linux app, which had none.
- The web app's browser toolbar colour follows the system's light or dark setting.

### Changed

- The whole app has a new look on the Bifrost design system: the Geist typeface, a large page title, pill
  buttons, and content on floating panels from tablet width up, in light and dark, from a 360 px phone to a wide
  desktop. Page content starts under the page title instead of being centred. On the web, what is typed into the
  sign-in's email and password fields is in Geist too.
- On a phone the bottom bar shows at most five items; with more destinations the last is **More**, which opens
  the rest. From tablet width up the navigation rail sits on a panel of its own beside the content, and on a
  desktop it becomes a sidebar with the app's mark and name.
- On a phone the Home overview shows one figure per row, beside its icon (it showed two per row, which cut a long
  figure such as the API's "Unreachable").
- Tables use the width of their panel, and status values are shown as coloured pills with an icon (Active,
  Deleted, Succeeded, Refused, Expired, and so on).
- A confirmation opens as a sheet from the bottom on a phone and as a dialog from tablet width up.
- On records and the profile, fields are at most 560 px wide, and a read-only field shows a focus outline when it
  is reached with the keyboard.
- The public pages (home, pricing, terms and policies, about) use the same design: Geist, the new accent, and
  light or dark following the system setting. Their text is 15 px (it was 16).
- The desktop window title is **Heimdall** (it was `heimdall_ui`).

### Fixed

- The README names the specification's use cases as UI-01 … UI-51 (it stopped at UI-46), and its tracker lists
  UI-47 to UI-51: the customer sign-up, Billing, the withdrawn checkout, Customer accounts and an application's
  permission to send registration invitations. The Development Workflow Document names the same range.
- The System Requirements Document's authorization matrix says a customer updates and logically deletes the scopes
  their own account pays for, as FR-CA-10 and the scope page do (it said read-only and hidden for every Scope
  Admin).

## [5.0.0] - 2026-12-18

Billing moves from Paddle to Moneta, our own billing system, with Stripe processing the card payment.
**This release needs heimdall-api 9.0**, whose plans list every price: deploy heimdall-api 9.0 first.

### Added

- A plan's prices show in every currency Moneta sells it in, BRL first, then USD, as in
  `R$ 49,00 / US$ 9.90 per month`, with "You pay in BRL or USD, depending on your billing country." under them
  (FR-CA-18), on **Billing**, `/pricing` and the home page.
- An account Moneta suspended for an unpaid bill, which still holds its subscription, shows "Suspended since
  <date>. Pay the open bill to restore your account, or write to <contact email> for help." on **Billing**, with
  **Manage payment** (Moneta's customer area) and no plan choice; its banner says "Pay the open bill to restore
  everything, or write to <contact email>." (AF-48h, AF-48i): after a lost dispute there may be no bill to pay.
- A subscription canceled in Moneta's customer area reads "Ends on <date>" in place of "Renews on <date>" (the
  API's `cancelsAtPeriodEnd`).
- **Forget pending checkout** on **System settings → Customer accounts** (UI-50, FR-CA-19), for a customer whose
  paid checkout never reached their account and whom **Subscribe** keeps telling "Your payment is being confirmed…".
  A row with a pending checkout says "Checkout pending since <date>" under its status; the action asks first, saying
  that the payment must be refunded and its subscription canceled in Moneta before, or the customer pays twice, and
  shows the API's message when it refuses (a checkout still open, or its payment processing). Needs the heimdall-api
  9.0 that lists `pendingCheckout`: the client refuses an account field it doesn't know, so this release and that
  API go out together. The actions column of the screen is now **Actions**.

### Changed

- **Subscribe** opens Moneta's hosted checkout at the address the API answers. Turning billing on needs no rebuild
  of the UI.
- The plan-change dialog says "A change that costs more is charged now and shows once the payment is confirmed; one
  that costs less starts at your next renewal." A bigger plan, or yearly in place of monthly, costs more.
- The current plan's **Choose** is enabled again: it asks "Keep your current plan?" ("A change waiting for your
  next renewal, if any, is canceled.") and takes back a cheaper plan chosen for the renewal (AF-48k).
- A plan the API lists without a price (billing off) shows its limits only, with no **Subscribe** or **Choose**,
  and under the plans "Plans can't be bought here right now. Write to <contact email> for help." (AF-48j).
- The terms of service and refund policy are at version 1.1: we sell the subscription and bill it
  through Moneta, Stripe processes the card payment, and the payment-failure timeline is Moneta's. The bundled
  privacy notice is heimdall-api's 1.8. The public pages say the same.

### Removed

- **Breaking:** the `/checkout` page and Paddle's checkout script.
- **Breaking:** the build settings `HEIMDALL_BILLING_PROVIDER`, `HEIMDALL_PADDLE_CLIENT_TOKEN` and
  `HEIMDALL_PADDLE_ENVIRONMENT` (Docker build arguments and `config/local.json` keys): remove them from the build.
- The fixed USD prices of `/pricing` and the home page: without the API's prices a plan shows its limits alone.
- nginx's own content-security policy for `/checkout`.

## [4.7.1] - 2026-12-17

### Changed

- The scope's **Sender name** is checked as the email service checks it: besides line breaks and `" < > @ \`, it
  refuses invisible characters, such as a bidirectional override or a zero-width space, with "Use no line breaks or
  invisible characters and none of " < > @ \.".

## [4.7.0] - 2026-12-17

### Added

- The scope's **Sign-in & sign-up** screen has a **Sender address** and a **Sender name** in its **Email links**
  card (heimdall-api FR-SR-16): with them set, every email Heimdall sends the scope's users and invitees comes from
  that address and name instead of Heimdall's. Only a System Admin can change them; a scope's owners see them
  read-only. They are sent only when changed, and an address the email service doesn't allow shows "Heimdall may not
  send from this address." under the address field.

### Changed

- The API client is regenerated from heimdall-api 8.5.0 (scope sender, invitation `delivery` and `code`). It reads
  heimdall-api 8.4.0 as well, so **deploy this release before heimdall-api 8.5.0**: this release's predecessor rejects
  the new keys.

## [4.6.0] - 2026-12-11

### Added

- The application page has a **Registration invitations** card with a **Can send registration invitations** switch
  (UI-51, heimdall-api UC-83). With it on, the application may invite people to its scope, and list and revoke the
  invitations it sent, with its own token, while the scope accepts invitations. A System Admin or an owner of the
  scope turns it on or off; a refusal shows the API's message. It is not shown for a deleted application.
- The registration invitations list shows an invitation an application sent as sent by that application: its name
  with an application icon, read by screen readers as "Application <name>".

### Changed

- The API client is regenerated from heimdall-api 8.4.0, which this release needs: the switch calls its new endpoint.

## [4.5.0] - 2026-12-10

### Added

- `/about` is a plain page that crawlers and the payment provider's domain review can read: what Heimdall is, who
  makes and sells it, Paddle.com as merchant of record, the contact address, and the documentation, pricing, legal
  and support links. A full page load used to get the app's empty shell, so a reader without JavaScript saw only
  the word "Heimdall". Inside the app, **About** still opens its screen.
- The site serves a `robots.txt` that lets every public page be read.

### Changed

- The public pages ask for access instead of a place in a queue: **Join the waiting list** is **Request access**,
  the hero's "Invite-only for now" is "Accounts opened by invitation", and the form's card, now at `/#get-started`,
  is **Get started with Heimdall**: "New accounts are opened by invitation. Leave your email and we'll be in touch to
  set yours up." The web sign-in screen's **Plans and waiting list** is **Plans and pricing**. Nothing behaves
  differently: the form still puts the address on the waiting list, and accounts are still opened by invitation.

### Fixed

- A missing file, such as `/sitemap.xml` or `/robots.txt` before this release, answers 404 instead of the app's
  shell with a 200. A path whose last segment has an extension counts as a file; the app's own addresses never do.

## [4.4.1] - 2026-12-10

### Changed

- The home and pricing pages show each plan's price without waiting for the API: Starter $9, Growth $29 and Scale
  $79 a month, or $90, $290 and $790 a year. They were "Price shown at checkout" whenever the API had no price,
  as in production while billing is off, so the pages listed no price at all. A price the API gives still
  replaces the listed one.

## [4.4.0] - 2026-12-09

### Changed

- The waiting list's form is on the home page at `/`: **Email**, the line about the privacy notice and **Join the
  waiting list**, in the waiting list's card, sent to the API by the page's own script. It answers as the app's form
  did (the API's message, a refused address kept in the field), and also says how long to wait when the API is
  asked too often. Without JavaScript the form stays hidden, and a note says to turn it on or to write to the
  contact address.
- The sign-in page's **Plans and waiting list** and the waiting-list link pages' **About Heimdall and its plans**
  open the home page. The installed apps, which have no site beside them, no longer show the link pages' one.
- A signed-out visitor the app itself takes to `/` is asked to sign in, on the web as in the installed apps.

### Removed

- The app's welcome screen at `/welcome`: the home page has its bands and now its form. `/welcome` redirects to `/`
  (301), so links and bookmarks to it still land on Heimdall's public page.

## [4.3.1] - 2026-12-09

### Changed

- The home page at `/` now looks like the welcome page: its top bar (**Plans**, **Documentation**, **Sign in**,
  **Join the waiting list**), the blue hero with the badge, buttons and mark, the six feature tiles with their
  icons, the three numbered steps, the plan cards with a monthly or yearly choice and live prices (as `/pricing`
  has them, "Price shown at checkout" otherwise), the waiting list's card, whose button opens the form at
  `/welcome`, and the dark footer with its Product, Legal and Account columns, at the welcome page's desktop, tablet
  and phone widths and in its light and dark colours. It is still plain HTML that reads without JavaScript, and
  still says who sells Heimdall. `/pricing`, `/legal`, `/terms`, `/privacy` and `/refunds` share the new top bar and
  footer, and every page takes the app's colours and the Roboto the image bundles.

## [4.3.0] - 2026-12-09

### Added

- `/` is a plain HTML home page of its own in the web image, so the payment provider's domain review, search
  engines and browsers without JavaScript read what Heimdall is at the site's root instead of the app's empty
  shell. It is written at build time from the welcome screen's own words and plans: what Heimdall does and how,
  each plan's limits with a link to `/pricing`, who sells it (Artur Rios, with Paddle as merchant of record), the
  contact address of the legal texts, **Sign in**, the waiting list, and the pricing and policy pages in its
  footer. `/index.html` redirects to `/`, and a calling application's `/?scope=` hand-off still opens the app.
- A tab signed in to the app that loads `/` (a reload of the home screen, say) is sent on to `/login`, which takes
  it home.

### Changed

- The **Heimdall** name at the top of `/pricing`, `/legal`, `/terms`, `/privacy` and `/refunds` links the home page
  `/` instead of `/welcome`.
- The installed web app starts at `/login` instead of `/`, keeping its identity (`id` `/`), and the app's page and
  manifest describe Heimdall instead of "Flutter front-end for the Heimdall API".

## [4.2.0] - 2026-12-08

### Upgrading

- **Release this first, then heimdall-api's stage-2c release right after.** It works with heimdall-api 8.2.0: the
  banner and the suspended states simply never appear until the API sends them. The previous heimdall-ui (4.1.0)
  cannot read scopes or the account from the stage-2c API, so do not deploy that API to an environment still on
  4.1.0. There are no new build arguments. The bundled privacy notice is its version 1.7.

### Added

- UI-48, a billing banner under the verification banner, for the account holder only: one message by priority,
  with **Open Billing** — suspended, past due by cause (failed payment, ended subscription, ended free plan), over
  the scope limit, or at the user limit. It is read again after Billing loads, after a checkout, a plan change,
  and a scope's creation or deletion. A screen reader announces it when it appears.
- **Billing** shows a suspended account's suspension date and the date its scopes are deleted, with the plan
  choice and no **Manage payment**, and words a past-due account's line by its cause.
- A scope whose account is suspended shows a notice on its screens and is read-only to its owners: create and
  edit actions are hidden or locked, while view, delete, revoke and withdraw stay. A System Admin keeps
  every action. A refusal with `402` shows the API's message, without a **Retry**; a co-owner who opens the scope
  itself sees "Scope unavailable" with a way back to the scopes.
- `/pricing`, `/legal`, `/terms`, `/privacy` and `/refunds` are plain HTML pages of their own in the web image, so
  the payment provider's domain review, search engines and browsers without JavaScript read each text at its own
  address instead of the app's shell. They are written at build time from the bundled texts and the public page's
  plans; `/legal` (terms and policies) links the others, and `/pricing` shows each plan's limits and fills in its
  prices from the API, or "Price shown at checkout". On the web, the public page's footer links **Pricing** and
  **Terms and policies**.

### Changed

- The bundled privacy notice is version 1.7.
- A full page load of `/terms`, `/privacy` or `/refunds` shows the static page; the app's own links to them still
  open its screens.

## [4.1.0] - 2026-12-06

### Upgrading from 4.0 to 4.1

- **Requires heimdall-api 8.1.0 or later; release them together, the API first.** Billing calls its
  checkout, plan change, portal and plans routes.
- **Requires yggdrasil 0.13.24 or later**, which passes heimdall-ui's billing build arguments: without them the
  image builds, but the arguments are never passed.
- Set the three build arguments for each environment that takes payments, on the Application Server as `ygg`, then
  deploy it. The client token is public by Paddle's design, so it is set with `--no-secret` (its name ends in
  `TOKEN`, which the variables store masks otherwise):

  ```bash
  ygg vars set heimdall-ui@<env> HEIMDALL_BILLING_PROVIDER=paddle
  ygg vars set heimdall-ui@<env> HEIMDALL_PADDLE_ENVIRONMENT=<sandbox|production>
  ygg vars set heimdall-ui@<env> HEIMDALL_PADDLE_CLIENT_TOKEN=<client-side token> --no-secret
  ```

  The UI's `HEIMDALL_BILLING_PROVIDER` and the API's must agree. Left empty here while the API is on Paddle,
  Billing still offers **Subscribe**, but `/checkout` says it isn't set up; with the API's billing off, the API
  answers `503` and Billing shows its message. The bundled privacy notice is its version 1.6.

### Added

- UI-49, `/checkout`: the page the payment link opens, which shows the payment provider's secure checkout for the
  transaction in its address, with **Try again** when it cannot be loaded. Only this page allows the provider's
  sources in its content-security policy.
- **Billing** takes payment: a customer chooses a plan and a monthly or yearly cycle and subscribes, changes plan
  after confirming, and opens the provider's portal, in the same window, with **Manage payment**. An account whose payment failed is
  told so, with the date to update it by. After paying, Billing says the payment was received and reads the
  account until it shows the subscription; **Subscribe** stays disabled meanwhile, and after 30 seconds a hint says to reload
  later. `/checkout` shows its failed state if the provider reports an error or opens nothing within 20 seconds, and
  `HEIMDALL_PADDLE_ENVIRONMENT` must be `sandbox` or `production`.
- The payment provider is replaceable: it sits behind a `HostedCheckout` interface in its own folder, a test keeps
  every other file from naming it, and the Operations document lists the steps to change it.

### Changed

- The welcome page shows the plans' prices and limits from the API. While they load, or if the request fails, each
  card shows "Price shown at checkout" and the page's own limits.
- The bundled privacy notice is version 1.6, which describes paying for a plan and the payment provider.

## [4.0.0] - 2026-12-04

### Upgrading from 3.x to 4.0

- **Requires heimdall-api 8.0.0 or later; release them together.** The invitation form sends the kind that API
  requires, and the customer screens read its new routes; this release is not meant to run against 7.x. Set its `HEIMDALL_CUSTOMER_INVITATION_URL` to
  this application's `/customer-sign-up` (for example `https://heimdall.example.com/customer-sign-up`). The bundled
  privacy notice is its version 1.5.

### Added

- UI-47, `/customer-sign-up`: a customer invited by a System Admin creates their account with the code from the
  email.
- UI-48, **Billing**: a customer sees their plan, its status, a free plan's last day, and their scopes and users
  against the plan's limits. It has no actions until billing through Paddle.
- A customer creates their own scopes, billed to their account and owned by them alone, and renames or deletes the
  ones their account pays for.
- UI-50, **Customer accounts** under System settings: System Admins list the accounts by status, grant or end a
  free plan, and open an account for an existing Scope Admin.
- Deleting or erasing a person first shows what goes with them: the billed scopes deleted, those of their own
  account left without a paying account and who still owns them, and the scopes that block it. Those keep a
  System Admin's deletion from being confirmed; an erasure request is still sent, and the preview says it waits
  for another owner. A permanent deletion's preview also names the deleted scopes and members its purge removes.
  The erasure request's button names the scopes it erases.
- A System Admin moves a scope whose paying account is frozen — its holder gone, logically deleted or suspended
  for erasure — to an owner's account, from the scope's page.
- A customer's new scope offers its Pending registrations and Invitations at once, without signing in again.

### Changed

- Heimdall's invitations ask whether they invite a customer or a System Admin, and may give a customer a free
  plan until a date; the list shows each invitation's kind and free plan.
- The waiting list invites the selected entries: Heimdall's invitation form opens with their addresses. It shows
  when each entry was invited and can list only those not invited yet.

### Fixed

- A free plan's last day shows its year on Billing and the invitation screens.
- A browser holding a restricted session (UI-30) now opens the waiting-list confirm and leave links, the public page,
  the terms of service and the refund policy, instead of being sent to the restricted session screen.

## [3.2.0] - 2026-12-04

### Changed

- The public page at `/welcome` is redesigned as Heimdall's front page: a pinned top bar, a hero, the six things
  Heimdall does, how it works, and the plans side by side with a monthly or yearly switch and the Growth plan marked
  most popular, then the waiting-list form and a footer. Every **Join the waiting list** scrolls to the form. The
  links to the source repositories are gone; the documentation is the page's one link outside the application.
- The terms of service and refund policy are no longer drafts: both are version 1.0, in force.

## [3.1.0] - 2026-12-03

### Upgrading

- **Requires heimdall-api 7.1.0**, which adds the waiting list (UC-70 to UC-73), with its
  `HEIMDALL_WAITING_LIST_URL` set to this application's `/waiting-list` (for example
  `https://heimdall.example.com/waiting-list`), so the email's links open the pages below. Release heimdall-api first: the bundled privacy notice is its version 1.4.

### Added

- UI-45, a public page at `/welcome`: what Heimdall is, its projects, the Starter, Growth and Scale plans with
  monthly and yearly prices, the notice that Heimdall is invite-only for now, and a form that leaves an address on
  the waiting list (`POST /api/waiting-list`), showing the API's answer. On the web a signed-out visitor to `/` lands
  there instead of on the sign-in screen, which links it; the installed apps still open on sign-in.
- The waiting-list email's links: `/waiting-list/confirm` and `/waiting-list/leave` act only when their button is
  pressed, so a mail scanner following links can neither confirm nor remove an address.
- Draft terms of service at `/terms` and refund policy at `/refunds`, public, naming Paddle as merchant of record.
  They are marked as drafts pending the owner's review.
- UI-46, the waiting list for System Admins at `/system-settings/waiting-list`, linked from **System settings**:
  confirmed or unconfirmed entries, oldest first, with a selection removed at once after confirming.

### Changed

- The bundled privacy notice is version 1.4, which describes the waiting list.

## [3.0.0] - 2026-12-03

### Upgrading from 2.x to 3.0

- **Requires Heimdall API 7.0.0 or later.** The API client is generated from its contract and holds every answer to
  it, and the About, System settings, invitation and sign-up screens call routes 7.0.0 added. Deploy heimdall-api
  7.0.0 first; this release is not meant to run against 6.x.
- **Scope administrators:** a scope's sign-in settings choose a registration mode instead of the self-registration
  switch, and Google sign-in cannot be on while the scope is Closed.
- Nothing changes in a build or a deployment's configuration.

### Added

- UI-40, About: an **About** screen at `/about`, last in the navigation, for every role and also signed out (without
  the shell) and in a restricted session. It shows the application's version, the API's (read from `GET /api/about`;
  "API version unavailable" when it cannot be read, the rest unaffected), the author, **Support the project** and
  **Documentation**, whose links open in the browser (#227).
- UI-41, a **System settings** destination for System Admins at `/system-settings`, where Heimdall's own sign-up is
  set to Closed or Invite only (`GET` and `PUT /api/system/registration-mode`), with a link to Heimdall's invitations
  (#227).
- UI-42, registration invitations: an **Invitations** sub-page for a scope (`/scopes/:scopeId/invitations`, linked from
  the scope's page to its owners and System Admins) and one for Heimdall (`/system-settings/invitations`). They send
  invitations to 1 to 50 addresses at a time with a chosen validity and show each address's outcome, list the
  invitations with a status filter and revoke pending ones after confirming (#227).
- UI-43, sign-up by invitation at `/sign-up`: name, email, password and an invitation code, checked as soon as it is
  complete. An invitation link's `code` prefills the form once and is removed from the address bar. The sign-in screen
  offers "Have an invitation? Create an account" where the scope accepts invitations, and shows "Your account is
  ready. You can sign in now." after a sign-up (#227).
- UI-44, an administrator's sign-up by Heimdall invitation at `/admin-sign-up` (the first System Admin is seeded),
  "Create your administrator account", with no Google sign-up and "Sign-up is closed." while Heimdall is Closed
  (#227).

### Changed

- A scope's sign-in settings choose its registration mode — Closed, Invite only, Open with invites or Open without
  invites — instead of the self-registration switch, and also set the scope's invitation link. A change that stops
  self-registration or invitations asks first and says what stops: sign-ups not yet confirmed, pending invitations,
  or both; after a conflict the scope is read again. Google sign-in cannot be on while the scope is Closed, nor
  Closed while it is on. A scope from an older API that does not send `registrationMode` is shown as Open without
  invites when its self-registration flag is on and as Closed otherwise (#227).
- The generated API client is regenerated for heimdall-api #316 (registration invitations, registration modes and
  `GET /api/about`) (#227).
- Flutter 3.47.7 → 3.50.1 (Dart 3.13.5 → 3.14.0) in CI, the container image and the Windows release workflow. The
  SDK constraint stays `^3.13.5`. Flutter 3.50 deprecates `package:flutter/material.dart` in favour of the
  `material_ui` package, so the application depends on `material_ui` directly (1.8.0 → 1.11.0, until now only
  through `go_router`) and imports it everywhere it imported the SDK's Material library. `flutter_markdown_plus`
  still draws with the SDK's Material theme, a different class, so the privacy notice wraps it in material_ui's
  compatibility bridge and keeps the application's colours in both themes. The SDK moves `test_api` 0.7.12 →
  0.7.14 in `pubspec.lock`. The generated API client is unchanged.
- 3.50.1 rather than 3.50.0: on an NVIDIA graphics card, a Linux build made with 3.50.0 shows only the
  application's top-right quarter, drawn into the window's bottom-left quarter (flutter/flutter#196418).
- The Linux runner makes Flutter's Wayland subsurface again when the window's display scale changes: Flutter 3.50
  sets its scale once, so after a move between monitors of different scales the contents came out twice their
  size or shrunk into a corner.
- Android build: Android Gradle Plugin 9.1.1 → 9.5.1, Kotlin Gradle Plugin 2.4.0 → 2.4.21 and Gradle 9.3.1 →
  9.9.1, at least the versions of Flutter 3.50's app template (9.3.1, 2.4.20 and 9.5.0); its Gradle plugin warns
  that older ones will soon be dropped.
- Dependencies on their latest stable versions: `flutter_riverpod` 3.4.3 → 3.5.0, `go_router` 18.1.1 → 18.1.4,
  `qr` 4.0.0 → 4.0.1, `web` 1.1.1 → 1.1.2, `retrofit_generator` 10.3.2 → 10.3.3 and `swagger_parser` 1.45.0 →
  1.46.0, with their transitive packages, and the `json_serializable` constraint follows the 6.15.2 already
  resolved. The generated API client's package moves to `build_runner` 2.17.1, `json_serializable` 6.15.2 and
  `retrofit_generator` 10.3.3. The regenerated client is unchanged.
- The Technology Stack Document's dependency tables match `pubspec.yaml`.
- The API client is generated by `swagger_parser` 2.3.0 (was 1.46.0), from the API's OpenAPI 3.1 document, and
  holds the API to its published contract. An answer carrying a field the specification does not declare, a `null`
  where it promises a value, or a value of the wrong type now shows "The API returned an unexpected response."
  with Retry instead of being read leniently (FR-UX-07). Requests leave an empty field out of the body instead of
  sending it as `null`, which the API treats the same way: clearing a scope's email link or privacy settings works
  as before. Issuing an application credential accepts only the API's `201`. The data export file is written from
  the API's answer itself, so it keeps every field as sent, `null` fields included. `swagger_parser.yaml` moves to
  the 2.x configuration, and `tool/generate_api_client.dart` percent-encodes path parameters in the new layout,
  including the methods written directly against Dio.
- The vendored API specification and the generated client match the Heimdall API's `develop` after it documented
  every response it gives (artur-rios/heimdall-api#304, #305): the readiness check's `503`, the rate limiter's `429`
  with `Retry-After`, and each endpoint's `400`/`401`/`403`/`404`/`409`/`422`/`429`/`500`/`503` envelope, with
  `text/plain` no longer offered. The client gains the `ObjectDataOutput` and `ProcessOutput` envelope models and
  keeps every method as it was, so the application sends and accepts the same requests and answers.
- The vendored API specification also documents the errors the API's web server answers before a request reaches
  an endpoint (artur-rios/heimdall-api#306): `400`, `408`, `414`, `431` and `505` with no body on every endpoint, and
  `413`, `408` and `400` with an envelope on the endpoints that read a request body. The generated client is
  unchanged.
- The vendored API specification also documents the remaining edge cases (artur-rios/heimdall-api#307): the
  plain-text `429`, `502`, `504` and `500` of the reverse proxy in front of the API in production, the bodiless
  `415` the endpoints that read a request body give for a body that is not JSON, and the `500` with no body the
  web server gives when a failure escapes the API's error handling. The generated client is unchanged.

## [2.0.0] - 2026-11-10

### Upgrading from 1.x to 2.0

Nothing to change in a build or a deployment. The Health screen is gone: system admins who used it, or bookmarked
`/health`, see the same information, per environment, in the yggdrasil console. This release still works against a
Heimdall API 5.x, which keeps the endpoint the screen used, and against 6.0, which removes it.

### Removed

- The Health screen (`/health`) and its navigation entry are gone: the yggdrasil console now shows what the detailed
  health report did. The dashboard's API tile still shows whether the API answered its liveness check, but no longer
  links anywhere. A bookmarked `/health` address now lands on the unknown-route screen.

## [1.11.0] - 2026-11-03

### Added

- `yggdrasil.yml` has a `sync` section: on a push to `main` whose checks pass, the pipeline copies `docs/requirements`
  into heimdall-docs and pushes the commit to its `main`, replacing the copy made by hand until now. The copy starts
  with the first release after yggdrasil's sync is in place.

### Changed

- The README links the Application section of the Heimdall documentation site, which now publishes the documents in
  `docs/requirements`. Each of those documents carries a `slug` in its front matter, so its address on the site stays
  the same if the file is renamed.

## [1.10.0] - 2026-10-30

### Fixed

- The Android release build now declares the `INTERNET` permission, which Flutter adds to debug and profile builds
  only, so an installed release APK can reach the API. The Android CI job fails if the built APK lacks it (#155).
- A request that fails without any answer, whatever Dio calls it (an unknown error or a bad certificate as well as
  a timeout), now offers **Retry** instead of a bare error (#169).
- Typing a name to confirm a permanent deletion no longer depends on leading or trailing whitespace in the stored
  name or in what was typed (#184).
- Opening a second password reset or email verification link in the same app run starts from a clean state instead
  of showing the previous link's result, which hid the reset form (#158).
- Verifying an email address no longer hides the signed-in administrator's own "verify your email" prompt unless
  their own address is now verified, as the API reports it; a link mailed to somebody else leaves the prompt (#170).
- Completing a second factor on a device whose secure storage refuses the session token now says the device could not
  store the session, instead of reporting an expired sign-in (#163).
- A user whose account needs a second factor now lands on the page they originally asked for after completing it,
  instead of on Home (#164).
- Signing in or confirming an erasure with Google now runs one flow at a time: a second token event, a click on
  Google's own web button while the password form submits, or a double tap on the erasure button no longer starts a
  second exchange or a second Google flow (#168).
- Submitting the create-owner dialog while the owners are still loading or another change is on its way now keeps
  the dialog open with what was typed and says nothing was sent, instead of closing as if the owner had been
  created (#165).
- Choosing an owner in the picker while the owners are still loading or another change is on its way now says nothing
  was sent, instead of closing silently as if the owner had been added (#165).
- The scope owners screen now pages its owners and its promotion list, and the promotion list can be searched by
  name or address, so a scope with more than twenty people no longer leaves the twenty-first unreachable. The rule
  that a scope must keep at least one owner now counts every owner the API reports, not the ones on the page (#159).
- The owner picker now opens on its loading state instead of the list it showed last time, which still held the
  owner just added and led to the API's "already an owner" refusal, and only the latest of overlapping searches
  writes its result (#166).
- The owner selector on an application's detail page now offers **Retry** after a failed read of the scope's
  people, and always shows the application's current owner, as a disabled entry when the loaded list does not
  contain them, instead of looking empty while Save would send the old owner (#167).
- Reloading an application, scope, person, permission or Google user while a save or delete is in flight now
  leaves that request alone, so its progress guard is no longer lost to the reload (#183).
- A change made to a list while it was still loading is no longer lost when a second change follows before the
  answer arrives: a search typed and then **Include deleted** flipped, or a filter and then another page, now both
  reach the request that follows. This applies to the scopes, people, applications, permissions, Google users,
  and erasure requests lists, as it already did to the audit trail and System Admins (#157).
- The audit trail now shows "The API returned an unexpected response." with **Retry** when the API answers with a
  body the app cannot read, as the other lists do, instead of staying on its loading placeholder (#160).
- The **Include deleted** switch on the scopes, people, applications, permissions and Google users lists is now
  announced by a screen reader as "Include deleted", and tapping its label turns it on or off, instead of the
  switch being unnamed with its label a separate stop that did nothing (#161).
- The delete confirmations no longer say the API can restore a deleted record, which it cannot: they now say the
  record is hidden and only an operator can restore it, from the database, within the retention window, and, for a
  person or a Google user, that after 90 days their personal data is anonymised and cannot be restored (#162).
- Android's back button and gesture, and the browser's Back, now return from a record to the list it was opened
  from, from a scope's own pages to the scope, from Security to the profile and from the System Admins list to
  Home, instead of closing the app; a link straight to a record arrives with its list underneath, and the page
  returned to shows the record as it now is. On Home and the main lists the back button still closes the app.
  Leaving an unsaved edit on a scope, person, application, permission, the profile, a scope's sign-in settings or
  a new scope, person, application or permission form now asks "Discard your changes?" whichever way it is left,
  and signing out asks about an edit left open on a page underneath (#156).
- The recovery codes shown after enabling or regenerating two-factor authentication can now be downloaded as
  `heimdall-recovery-codes.txt`, one code per line, as FR-AU-19 asks; closing or reloading the tab while they are
  shown was already confirmed with the browser (#181).
- A signed-in session now ends when its token expires, with the "session ended" notice on the sign-in screen,
  instead of leaving the expired session's data on screen until the next request is refused (#182).
- The browser tab and history entry now name the screen ("Permissions - Heimdall") on every screen, and follow the
  screen on top when a record is opened over its list (#178).
- At a large text size, a record on a phone-sized list no longer runs its labelled values (such as Google Sign-In
  or Owners) off the edge of the card: the value drops under its label. The navigation rail's destinations on a
  tablet or desktop are now the 48-pixel tap target the platform guidelines ask for (#176).

### Changed

- The setup and contributor documents now match the repository (#174). The Testing Specification no longer lists an
  `integration_test/` level that does not exist and says what CI does with coverage, the README and the Technology
  Stack ask for Dart 3.13.5+ (Flutter 3.47.7+), and CONTRIBUTING.md explains how to add a list screen, a detail
  screen and a test, and where a shared widget lives.
- The operations document and the comment in the web image's `nginx.conf` now say that yggdrasil's edge, from
  0.7.4, leaves the image's Referrer-Policy in place, so `/password-reset` and `/verify-email` send `no-referrer`
  in deployed environments too. Behind a proxy that replaces the header, the token removed from the address at
  start-up remains the protection. The `curl -sI` check in the document now shows the headers production returns.
- The search boxes and **Include deleted** switch of the scopes, people, applications, permissions and Google users
  lists, and the loading, failure, empty and rows choice of those lists and the erasure requests list, are now one
  shared widget each, so the lists look and behave alike (#160).
- Confirmation dialogs for destructive actions (deleting, revoking, discarding, turning Google Sign-In or two-factor
  authentication off, generating new recovery codes, removing an owner, leaving without a one-time secret or recovery
  codes, lifting a processing restriction, requesting erasure, and re-applying erasures) now show their confirm
  button in the error colours, and **Cancel** takes the keyboard focus, so pressing Enter by reflex does not confirm
  them (#173).
- The delete and permanent-delete panel, its confirmations and their wording are now one shared widget on the
  person, Google user, scope, application and permission pages, so they say the same thing everywhere (#180).
- The confirmations, warnings and "saved" messages across the application, and the "session ended" message on the
  sign-in page, are now one shared notice. The sign-in page's messages are announced by a screen reader when they
  appear, as the others already were. The scope owners screen and the invitations card, which had their own banner,
  now use the same look, and the notices on the scope pages and the profile page no longer have private copies
  (#171).
- The person page opened from the System Admins list now lives at `/system-admins/<id>`, under the list, so Back
  returns to it; a link to its earlier address, `/persons/<id>`, still opens the page there (#156).
- Home now reuses a dashboard read in the last minute instead of issuing about forty requests every time it is
  shown, so going back to it from another screen settles at once. Creating or deleting a scope, person,
  application, permission or Google user, renaming or updating a scope, changing a scope's sign-in settings, or
  changing a scope's owners, makes the next visit read again, and **Refresh** always does (#172).
- The applications list now remembers an owner's name for five minutes instead of reading every owner again on each
  visit; a name older than that is read again, and **Retry** forgets every name at once. Saving a person's changes
  also forgets them, so a renamed owner is shown by their new name (#179).
- The analyzer now enforces `strict-inference`, `discarded_futures`, `unnecessary_lambdas`, `directives_ordering` and
  `close_sinks`, so a future dropped by accident, a closure that should be a tear-off, an unsorted import or an
  unclosed stream controller fails `flutter analyze`. The fire-and-forget calls the app makes on purpose are now
  written as `unawaited(...)` (#177).
- Pull requests now build the web release, so a change that breaks it is seen before the release merge, and the CI test
  run produces `coverage/lcov.info` and uploads it as an artifact, with no threshold. The Windows and Android builds
  also run weekly, every job has a timeout, and the operations document lists the new triggers (#177).
- `go_router` is now 18.1.1, `build_runner` 2.17.1 and `retrofit_generator` 10.3.2, with the transitive packages that
  were behind (`material_ui`, `cupertino_ui`, `google_sign_in_android`, `google_sign_in_ios` and others) brought up
  to date. The generated API client is unchanged by the newer generator (#185).

## [1.9.0] - 2026-10-19

### Added

- A **Scope invitations** card on Home lists the invitations to co-own a scope that the signed-in administrator has
  not answered yet (the scope, who invited them and the expiry), with **Accept** and **Decline**, each confirmed.
  After accepting, the scope appears in the scope list and on the dashboard. An invitation that was withdrawn,
  expired or already answered is reported in the API's words and the list is read again (UI-39).
- The scope owners screen lists **Pending invitations**, with each person's address and the expiry, and withdraws one
  after a confirmation (UI-14).

### Changed

- Adding an existing administrator as a co-owner while signed in as a Scope Admin now shows "Invitation sent" and
  lists the person under **Pending invitations**: the heimdall-api release that carries scope invitations invites
  them instead of adding them, and they become an owner only by accepting. The client tells the two apart by the
  answer's `invited` field. A System Admin's add is unchanged. **Deploy order:** deploy this heimdall-ui release
  **before** the heimdall-api release that carries scope invitations. Against an older API it behaves as before: the
  add is immediate, and the invitation listings, which that API does not have, show nothing.

## [1.8.0] - 2026-10-16

### Changed

- Release signing of the Android app uses the keystore from the environment when configured
  (`HEIMDALL_UI_KEYSTORE_PATH`, `HEIMDALL_UI_KEYSTORE_PASSWORD`, `HEIMDALL_UI_KEY_ALIAS` and
  `HEIMDALL_UI_KEY_PASSWORD`), or from a git-ignored `android/key.properties`. Without them the release build uses
  the debug key and prints a warning in the build output; such a build is for testing only. A partial configuration
  fails the build.
- The web image now sends an enforced Content-Security-Policy, which allows the page to load script and connect only
  to its own origin, the API's origin, Google Sign-In, Google profile pictures (`*.googleusercontent.com`), and
  Google's font service for characters the bundled font has no glyphs for, such as emoji and Chinese, Japanese or
  Arabic text. The API's origin comes from `HEIMDALL_API_BASE_URL`, which must now be an absolute `http(s)` URL.
- On the web, a calling application now hands over the target scope in the URL, as `?scope=<scope id>` on any page,
  instead of writing it into the UI's session storage, which only worked from the UI's own origin. The UI keeps it for
  the tab and removes it from the address bar; a value that is not a scope id is ignored. Callers must not be hosted
  on the UI's origin. Writing the session storage value from the same origin keeps working.
- On the web, a session now belongs to its browser tab: each tab signs in on its own, and the token is no longer kept
  where other tabs can use it. Reloading the tab keeps you signed in, and signing out clears it. A browser that
  restores a closed tab may restore its session too, so sign out on a shared computer.
- A release build of the Windows, Linux or Android app now refuses to start when its API address is not `https://`,
  instead of sending passwords and tokens in the clear, and shows a screen saying why. The local API at `localhost` or
  `127.0.0.1` is still allowed.

### Fixed

- Recovery code fields no longer let the keyboard autocorrect or complete what is typed, and type capitals, so the
  longer `XXXX-XXXX-XXXX-XXXX` codes go to the API exactly as written; codes in the older `XXXX-XXXX` form keep working.
  The security screen says that a set in the shorter form can be replaced by generating new codes, which are stronger.
- Changing your own email address while the email sign-in method is on is refused by the API; the profile now shows
  why, keeps what you typed, and offers **Open security settings** to turn the method off first.
- When the API holds back an account email (a new verification link, the code that sets up the email sign-in method,
  or an email change's notice) because one was sent recently or the day's limit is reached, its message is shown with
  how long to wait, and the button that would ask again stays disabled until then, for at most a day. The same applies
  to sending a new sign-in code when the API says to wait, whose button counts the wait down. A wait of minutes or
  hours is now named in minutes or hours instead of seconds, and an unreadable, zero or out-of-range wait no longer
  shows a nonsensical one. Creating a person or a co-owner while the API is rate limiting keeps the form as typed.
- A mistyped password or code when turning two-factor authentication on or off, confirming its setup, generating new
  recovery codes, changing your own email address or asking for erasure is shown on the form and keeps you signed in
  when the API answers "The password or code is incorrect.", which it now gives for all of these, and for a check it
  has paused after repeated failures. A wrong setup code, now answered `401`, no longer signs you out either. The
  earlier messages are still recognised.
- After saving a copy of your data, the screen now also says that the file holds your personal data and is not
  encrypted, and that it should be kept somewhere private and deleted when no longer needed.
- Choosing the System Admin role when creating a person now asks for confirmation before anything is sent, saying the
  person will be able to administer every scope. The password fields for a new person and a new scope co-owner are
  now marked as new passwords, so a password manager no longer offers, or offers to overwrite, the creating admin's
  own saved password.
- A copied credential secret, authenticator setup key or set of recovery codes is now cleared from the clipboard after
  60 seconds where the platform allows, unless something else has been copied since. When the app cannot read the
  clipboard at that moment, as in the background, the check waits and runs each time the app returns to the
  foreground until it can. It is not attempted in a browser, and it does not happen if the app is closed first. On
  Android the window is also kept out of screenshots, screen recordings and the recents thumbnail while a secret or
  recovery codes are on screen.
- On the web, the token of a password reset or email verification link is now removed from the address as the page
  opens, so it no longer stays in the address bar or the page's history entry, and later requests do not carry it;
  reloading the page afterwards needs the link again. The web image's nginx asks for no Referer from those two pages;
  in deployed environments Referrer-Policy is set by the reverse proxy.
- A session token kept in the browser's local storage by an earlier version, and the key it was encrypted with, are
  now removed when the UI opens, instead of lingering until the token expired.
- A link whose id is not a well-formed identifier now shows "Not found", and every id is sent to the API as one
  encoded part of the address.
- Requests now always act as the person the screen shows. A tab used to pick up the session of whoever signed in or
  out in another tab of the same browser, while still showing its own.
- Signing out of a Google session could leave you signed in, with the Sign out button doing nothing, when Google's
  sign-out or the API's failed unexpectedly or never answered. The session now always ends, within a few seconds, and
  the stored token is always removed. A Google sign-in that failed unexpectedly, or was refused and whose clean-up
  failed, kept its spinner turning; it now says so and offers the button again.
- A response that arrived after signing out could fill the screen the next person to sign in on the same device opened
  first: lists, records, the dashboard, the profile, two-factor and restricted-account screens. Such responses are now
  dropped. A scope's Sign-in & sign-up settings are also cleared at sign-out, as every other screen's are.

## [1.7.0] - 2026-10-15

### Added

- **System Admins list** — a System Admin can see and search the system's System Admins from Home, and open their
  person pages.
- **Application credentials** — administrators can issue an application a secret (shown once), see its credentials, and
  revoke them.
- **Account emails** — administrators can have a verification link or a password reset link sent to a person's own
  address.
- **Pending registrations** — a scope's owners and System Admins can see who signed up but has not confirmed, and
  discard a registration.
- **Audit log** — System Admins can browse the audit trail, newest first, filtered by dates, action, actor, target and
  outcome; identifiers can be copied or used as a filter.
- A **Sign-in & sign-up** screen for each scope, opened from the scope's page. It holds the Google Sign-In switch
  (moved from the scope's page), a new self-registration switch, and the links the scope's verification and
  password-reset emails point at, so a client application's own screens can receive them. Opening self-registration
  without a verification link, and closing it, each ask first and say what will happen.
- **Send a new code** on the two-step verification screen when the code comes by email. It waits 30 seconds between
  sends and, after three, offers to start the sign-in again, matching the API's limit.
- An **Erasure requests** screen for System Admins: the erasure requests not yet carried out, soonest deadline first,
  with the overdue and blocked ones marked and an overdue-only filter. From it, **Re-apply erasures** runs the
  post-restore step: paste the identifiers from the logs, confirm, and see what was anonymised again.
- **Restrict processing of my account** on the profile. It asks why, offering the four grounds the law allows in
  plain words, says that the account is suspended until the restriction is lifted, and then signs the person out.
  Signing in again opens the restricted session, from which the restriction is lifted or the person's data
  downloaded or erased. The API's answer is shown as it comes, including when processing is already restricted.

### Changed

- Changing your email or turning on 2FA now asks for your password; you sign in again afterwards. Changing your email
  also asks for a code from your authenticator app, or a recovery code, when two-factor authentication is on. Turning
  two-factor authentication off, and generating new recovery codes, sign you out too, once any new codes have been
  shown, and you sign in again. The sign-in screen says "Your sign-in details changed. Sign in again." A wrong
  password or code is shown on the form and keeps you signed in.
- On a person's page, your own email address is read-only; it is changed from your profile. Administrators changing
  somebody else's address are not asked for a password.

### Fixed

- A list screen stayed on its loading placeholder for good, with no error and no Retry, when the API answered with a
  body the app could not read. The ten paged lists (people, scopes, applications, permissions, Google users, erasure
  requests, pending registrations, System Admins, a scope's users and the audit log) now show "The API returned an
  unexpected response." with Retry.
- The System Admins list could be left on an empty page with no pager when the last admin of the last page went
  away. It now steps back to the last page that still exists, as the other lists do.
- On a short window, or with a soft keyboard open, a System Admin's navigation rail ran off the bottom and its
  last destinations could not be reached. The rail now scrolls.
- Closing or refreshing the browser tab while a credential's secret was still to be stored lost the secret
  without a word. The browser now asks before leaving, as the app already did for Back and in-app navigation.
- The request log of a debug build printed every request's headers, the bearer token among them. It now
  writes one line per request, with the method, path, status and duration, and never headers, query strings, bodies
  or an error's text. Release builds log nothing, as before.
- When the API could not be reached, most screens showed the HTTP library's own text, such as "The connection
  errored: … This indicates an error which most likely cannot be solved by the library." Every screen now says
  "Could not reach the API. Check your connection and try again."
- Rate-limited requests now say so, and how long to wait when the API tells us.
- Password sign-in sent no scope, so a person with the User role was always told their credentials were invalid.
  It now sends the configured scope, the same one Google sign-in sends; with none configured only administrators can
  sign in, as before.
- Signing in with Google ended the session almost at once: the home screen read the account as a person, the API
  answered that no such person exists, and the interface took that to mean the account had been deleted. A Google
  session now reads its own Google user record. The profile shows the name, email and picture read-only, since they
  come from the Google account, and offers **Security** and **Restrict processing of my account**; the home screen
  shows the Google account's name and email.

## [1.6.1] - 2026-10-12

### Fixed

- Password manager extensions such as Bitwarden still could not fill the sign-in form on the web. Flutter only puts
  an input in the page while a field has focus, gives the other field no size, and removes both as soon as focus
  moves, so an extension never found a login form. On the web the email and password are now real inputs that are
  always in the page, at full size, in one sign-in form, and the form tells the extension when the credentials are
  submitted so it can offer to save them. A space can be typed in either field, and Tab and the arrow keys behave as
  in any web form.

## [1.6.0] - 2026-10-12

### Added

- A home dashboard replaces the "Your profile and security" button. Everybody sees their own account: the address
  and whether it is verified, whether two-factor authentication protects it, and their role, each one tap from where
  it is changed. A System Admin or Scope Admin also sees an overview of the scopes they administer: how many there
  are (and how many are deleted), the Users, applications, permissions and Google users in them, how many have Google
  Sign-In on, and whether the API is reachable. Below it, each scope is listed with its own counts and opens with a
  tap. The figures come from the listings the administrator could open themselves, summed over their first ten
  scopes, and the dashboard says so when there are more. A count that cannot be read shows as "—" rather than as
  zero. A refresh button and pull-to-refresh read them again.
- A **Home** destination in the navigation. A User, who was offered only Profile, now has navigation too.
- The version of the app — "Heimdall UI v1.6.0" — at the bottom of every screen, signed in or not. It is kept in
  `pubspec.yaml` and `lib/app/app_version.dart`, which are set when a release's changelog is finalized; a test and
  the Branch Policy workflow keep them in step with the release (see CONTRIBUTING.md).

### Changed

- A record's fields are read-only until **Edit** is pressed, on the scope, person, application and permission
  detail screens and on the profile. Editing offers **Cancel**, which puts back what the API holds, and **Save
  changes**; a successful save ends the edit. Somebody who may not change a record is not offered Edit at all.
- The back control sits before the title, where it is expected, instead of among the actions on the right. Scope
  detail and the create screens have one too; on a create screen it asks before discarding what was typed.
- The navigation shows the current destination with a filled icon.
- The scope detail screen counts the scope's owners instead of listing their identifiers, and the person and
  application screens put the deletion controls last.
- Form dialogs scroll instead of overflowing when a phone's keyboard is open.

### Fixed

- Signing out forgot nothing: the next person to sign in on the same device was first shown the previous one's
  scopes, filters and records, and inherited their dismissed verification prompt.
- Deleting the last item of the last page of a listing left an empty "nothing here yet" page with no pager to go
  back with. The listing now moves to the last page that exists.
- A search, filter or page change made while a listing was still loading was silently dropped. It is now asked as
  soon as the first answer arrives. Returning to a listing shows the search it is still filtered by.
- Freshly issued recovery codes were lost, with no warning, by tapping a navigation destination or signing out;
  only the back button asked first. Every way off the security screen now asks. Leaving with the system back
  gesture now leaves after confirming, instead of needing a second press.
- Pressing Enter twice on the sign-in or two-factor screen sent the attempt twice.
- The owner picker for an application said nobody could own one when the scope's owners simply could not be read,
  and kept that answer for the whole session. It now says the list could not be read and offers a retry, and it
  is read again after the scope's owners change.
- On a scope or record detail screen, starting a save, a deletion or a Google Sign-In change while another was in
  flight could leave a spinner that never stopped or a switch showing the wrong state. Each now waits for the
  other.
- A create form, or the password recovery screen, reopened showing the refusal or confirmation of an earlier
  visit. They now start clean.
- After a Scope Admin removed their own ownership, the owners screen offered a Retry that could only fail. It now
  says the scope is not theirs and goes back to the scopes.
- "Choose an owner for the application." stayed on screen after an owner was chosen.
- "Saved." stayed on a record after further edits.
- A co-owner the API refused, say for an address already taken, had to be typed again from scratch: the dialog
  closed before the answer came. It now stays open with the refusal shown above what was typed.
- An application's owner whose name could not be read once, for example over a dropped connection, was shown by
  identifier for the rest of the session, and a renamed owner kept their old name. Only a definite answer is
  remembered now, and reloading the listing reads the names again.
- Leaving an unsaved create form or an unsaved edit through the navigation, the back control or signing out
  dropped it without asking. Every way off the screen now asks first; only Cancel did before.

## [1.5.1] - 2026-10-12

### Fixed

- Browser password managers such as Bitwarden can fill the sign-in form. On the web each credential field was its own
  one-input form, so the email and password never appeared together and the form was not recognised as a login.

## [1.5.0] - 2026-10-11

### Added

- The scope detail screen shows the scope's ID, with a button to copy it. A calling application passes this ID to
  Heimdall to create and authenticate its users, and no screen showed it before.
- A Heimdall favicon and app icons — a white shield with a keyhole on the theme blue — replace Flutter's defaults. The
  web manifest is named "Heimdall" and uses the theme color.

## [1.4.0] - 2026-10-11

### Added

- A restricted session (UI-30). A person or Google User whose processing is restricted at their own request can
  sign in again, and the API answers with a token that admits only their own data-protection rights. Instead of
  landing on screens that would all fail with `403`, they reach a single screen at `/restricted` — and the privacy
  notice — that says plainly why, and offers four actions: **Lift the restriction** (they are then signed out, and
  the sign-in screen says to sign in again for full access), **Download my data** (a JSON file: a browser download
  on the web, the downloads folder elsewhere), **Request erasure** (confirmed with the password, or by signing in
  with Google again for a Google User), and **Sign out**. The session is recognised from the sign-in answer's
  `processingRestricted` flag and, when restored from storage, from the token's `subjectRightsOnly` claim.
  Requires heimdall-api 1.3.0 (artur-rios/heimdall-api#162); the vendored API specification and the generated client
  carry the new flag. Dependency: `path_provider` 2.1.6, already in the tree, is now a direct one.

## [1.3.0] - 2026-10-09

### Added

- A System Admin can own a scope. The create-scope form has an **Add me** button beside **Add owner**, and the owner
  picker lists System Admins as well as Scope Admins when a System Admin opens it, so a first scope can be created
  before any Scope Admin exists. Requires heimdall-api 1.2.0, which accepts System Admin owners; the vendored API
  specification and the generated client carry its updated descriptions.

### Changed

- Dependencies on their latest stable versions: `go_router` 17.5.0 → 18.0.2, `dio` 5.11.0 → 5.11.1,
  `shared_preferences` 2.5.5 → 2.5.6, `build_runner` 2.15.1 → 2.16.2 and `retrofit_generator` 10.2.8 → 10.2.11,
  with their transitive packages; the generated API client's own constraints follow, and its `retrofit` 4.9.2 →
  4.10.0. go_router 18 only moves onto the `material_ui` and `cupertino_ui` packages, so no application code
  changes. The regenerated client gains one `// ignore_for_file: type=lint` line in each `*_client.g.dart`. Flutter
  3.47.7 is still the latest stable release.
- Android build: Android Gradle Plugin 9.0.1 → 9.1.1, Kotlin Gradle Plugin 2.3.20 → 2.4.0 and Gradle 9.1.0 → 9.3.1,
  the newest Flutter 3.47.7's tooling supports. Newer releases (AGP 9.4, Gradle 9.8, Kotlin 2.4.21) are past its
  known range and wait for a Flutter release that supports them.
- CI: `actions/upload-artifact` v6 → v7.
- The Technology Stack Document's dependency tables match `pubspec.yaml` again; several constraints there had
  fallen behind.

### Fixed

- Submitting the create-scope form without an owner did nothing: no request, and no message. The form now says
  "Add at least one owner — a Scope Admin, or yourself." under the owners, and clears it once one is added.
- Every form says what is stopping it from being submitted. The first refused field is scrolled into view with its
  message, so an error above the fold no longer looks like a dead button. The application forms refuse a missing
  owner on screen, including when the scope has nobody who could own one. Each edit screen's disabled **Save
  changes** button now says "No changes to save yet."

## [1.2.0] - 2026-10-09

### Added

- A public privacy notice at `/privacy`, linked from the sign-in screen, for Google's consent screen to name as the
  application's privacy policy. It opens signed in or out, and shows the Heimdall API's own Privacy Notice — version
  and date included — bundled verbatim from the API repository and refreshed with
  `dart run tool/refresh_privacy_notice.dart`. Dependencies: `flutter_markdown_plus` 1.0.12 renders it, and
  `url_launcher` 6.3.3 opens its links.

### Changed

- Flutter 3.44.9 → 3.47.7 (Dart 3.12.2 → 3.13.5) in CI, the container image and the SDK constraint. The Dart 3.13
  formatter reflows some existing code, and the Flutter tool now excludes the build and platform directories from
  analysis. The generated API client is unchanged.

### Fixed

- The health check calls `GET /api/healthcheck` and `GET /api/healthcheck/detailed`, where the Heimdall API now
  serves them alongside every other endpoint, instead of `/HealthCheck`. The vendored API specification and the
  generated client carry the new routes.

## [1.1.0] - 2026-10-09

### Changed

- The vendored API specification and the generated client now match the Heimdall API's `develop` branch: the
  client carries the data-export, erasure, processing-restriction and two-factor code resend endpoints and a
  scope's lawful basis and privacy notice. No screen uses the new endpoints yet.
- The vendored API specification and the generated client are synced again with the Heimdall API's `develop`
  after its review fixes: `GET /api/scopes` is documented as open to Scope Admins (their own scopes), the two-factor
  status and data-export descriptions are no longer swapped, and the data subject rights endpoints say a restricted
  subject can reach them. Only documentation comments in the client change.
- Dependency: `flutter_riverpod` 2.6.1 → 3.4.3. Family controllers take their argument through the constructor,
  `Override` and the family types come from `flutter_riverpod/misc.dart`, and `AsyncValue.valueOrNull` becomes
  `value`. Riverpod 3's automatic retry of failing providers is turned off for the whole app
  (`ProviderScope(retry: …)`), so a failure is shown once and retried by the user, as before.
- `HEIMDALL_API_BASE_URL` defaults to `http://localhost:8080`, the local heimdall-api's Docker Compose port, instead
  of `http://localhost:5000`. A build that sets it is unaffected.
- Four deployment environments: `local` (Docker Desktop on Windows, by hand), and `development`, `homologation` and
  `production`, which share one VPS and are deployed by yggdrasil — `develop` to development, `release/x.y.z` to
  homologation, the release pull request to production. Development and homologation run on demand. Every deployed
  build calls the API under its own origin; the README and the Operations & Infrastructure Document list each
  environment's API base URL, and `config/local.json.example` holds the local values for `--dart-define-from-file`.

### Fixed

- The vendored API specification (`api/heimdall.json`) names the Heimdall API's actual licence, "ArturRios.Heimdall
  — Proprietary License", instead of MIT. The generated client is unchanged: it does not carry the licence.
- Saving a scope's name or description no longer clears the lawful basis and privacy notice address set for it
  through the API. The API replaces both on every update, and the edit now sends back the values the scope holds.
- Signing in as a Scope Admin no longer leaves the app spinning, at sign-in and at every later start-up: the
  owned-scopes claim the API writes as one comma-separated string is read as such. The person's id is read from the
  API's `id` claim, so the profile screen and the "this is you" checks work for every role.
- A mistyped second-factor code at sign-in keeps the challenge open for another try, instead of ending it and sending
  the person back to sign in.
- A wrong password or code when turning two-factor authentication off or regenerating recovery codes is shown on the
  screen, instead of signing the person out as if their session had expired.
- Turning two-factor authentication off works. The dialog asks for the password and a code or recovery code, both of
  which the API requires; it used to send only one, which the API always refused.
- When the API rejects a Google session's token, the session ends once. It used to call the API's Google sign-out
  with the rejected token, which was rejected again and started another sign-out, without end.
- Start-up no longer stays on the loading screen when the platform's secure storage cannot be read (on Linux, a
  keyring that is not running or is locked), and signing in says so when the session cannot be stored.
- A User can reach their profile and two-factor settings from the home screen, which now names the signed-in
  person instead of showing an empty "Signed in as".
- An application's owner is chosen from the scope's owners only, and a Scope Admin creating one is offered only
  themselves — the only owners the API accepts.
- A Scope Admin is shown a scope's name and description, and a co-owner's record, read-only instead of being offered
  saves and deletions the API refuses. Health and diagnostics appear in a Scope Admin's navigation, matching the
  read-only access they already had.
- Forms check what the API checks before sending: passwords of at least 8 characters when creating a person or
  resetting a password, names up to 200 and descriptions up to 500 characters, and email addresses with exactly one
  `@` that has text on both sides.
- Error banners are announced by screen readers, the two-factor QR code is labelled, every back button has a
  tooltip, and the web page declares its language.

### Security

- The Android app opts out of auto backup, so the encrypted session token is never copied to a cloud backup or to a
  device that cannot decrypt it.

## [1.0.1] - 2026-09-29

### Fixed

- The web build routes on the URL path instead of the hash, so the password reset (`/password-reset?token=`) and
  email verification (`/verify-email?token=`) links the API emails open their screens instead of sending the caller
  to sign-in with the token lost.

## [1.0.0] - 2026-09-29

First release.

### Added

- One Flutter codebase for web, Windows, Linux and Android, over a client generated from the Heimdall API's OpenAPI
  specification.
- Sign-in with an optional two-factor challenge, password recovery and reset, email verification and its resend,
  and Google Sign-In and sign-out.
- Routes guarded by session and role (System Admin, Scope Admin, User), with an adaptive shell and light and dark
  themes.
- Own profile editing and two-factor authentication management.
- Administration of scopes (including their owners and Google Sign-In), persons, applications, scope permissions
  and Google users, each with logical and permanent deletion.
- An API health and diagnostics screen.
- A container image that serves the web build with nginx on port 8080, with a `/healthz` probe.

[Unreleased]: https://github.com/artur-rios/heimdall-ui/compare/v5.0.0...HEAD
[5.0.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.7.1...v5.0.0
[4.7.1]: https://github.com/artur-rios/heimdall-ui/compare/v4.7.0...v4.7.1
[4.7.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.6.0...v4.7.0
[4.6.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.5.0...v4.6.0
[4.5.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.4.1...v4.5.0
[4.4.1]: https://github.com/artur-rios/heimdall-ui/compare/v4.4.0...v4.4.1
[4.4.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.3.1...v4.4.0
[4.3.1]: https://github.com/artur-rios/heimdall-ui/compare/v4.3.0...v4.3.1
[4.3.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.2.0...v4.3.0
[4.2.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.1.0...v4.2.0
[4.1.0]: https://github.com/artur-rios/heimdall-ui/compare/v4.0.0...v4.1.0
[4.0.0]: https://github.com/artur-rios/heimdall-ui/compare/v3.2.0...v4.0.0
[3.2.0]: https://github.com/artur-rios/heimdall-ui/compare/v3.1.0...v3.2.0
[3.1.0]: https://github.com/artur-rios/heimdall-ui/compare/v3.0.0...v3.1.0
[3.0.0]: https://github.com/artur-rios/heimdall-ui/compare/v2.0.0...v3.0.0
[2.0.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.11.0...v2.0.0
[1.11.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.10.0...v1.11.0
[1.10.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.9.0...v1.10.0
[1.9.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.8.0...v1.9.0
[1.8.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.7.0...v1.8.0
[1.7.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.6.1...v1.7.0
[1.6.1]: https://github.com/artur-rios/heimdall-ui/compare/v1.6.0...v1.6.1
[1.6.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.5.1...v1.6.0
[1.5.1]: https://github.com/artur-rios/heimdall-ui/compare/v1.5.0...v1.5.1
[1.5.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.4.0...v1.5.0
[1.4.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/artur-rios/heimdall-ui/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/artur-rios/heimdall-ui/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/artur-rios/heimdall-ui/releases/tag/v1.0.0
