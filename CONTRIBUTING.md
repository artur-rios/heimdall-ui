# Contributing

This repository lives at <https://git.techcraftsmen.net/artur-rios/heimdall-ui>. GitHub is a read-only mirror:
open pull requests on the git server, not on GitHub.

## Prerequisites

The toolchain for each target is listed under [Prerequisites](./README.md#prerequisites) in the README; check it
with `flutter doctor`. After cloning, run `flutter pub get`.

## Project structure

| Path | Responsibility |
| --- | --- |
| `lib/app/` | Application root, router and its guard, themes |
| `lib/core/` | Configuration, HTTP and interceptors, envelope unwrapping, result model, token storage |
| `lib/features/<feature>/data/` | Repository implementations over the generated client |
| `lib/features/<feature>/domain/` | Entities and repository interfaces |
| `lib/features/<feature>/presentation/` | Screens, widgets, and controllers |
| `lib/shared/` | Widgets with no feature knowledge — the adaptive shell, breakpoints |
| `packages/heimdall_api_client/` | The generated API client (never hand-edited) |
| `api/heimdall.json` | Vendored snapshot of the API's OpenAPI specification |
| `tool/` | Specification and privacy notice refresh, client generation, and the static home, pricing and legal pages |
| `assets/privacy/` | Verbatim copy of the API's privacy notice, shown at `/privacy` |
| `test/` | Mirrors `lib/` one directory at a time |
| `docs/requirements/` | The specification documents |

Presentation code never imports `package:heimdall_api_client`; it depends on the domain repository
interfaces, and only `data/` knows the generated types exist.

## Generated API client

The generated API client is committed, so no generation step is needed for a normal checkout. To
regenerate it after the API's specification changes:

```bash
dart run tool/refresh_openapi.dart ../heimdall-api/docs/openapi/heimdall.json
```

```bash
dart run tool/generate_api_client.dart
```

Commit the refreshed specification and the regenerated client together — CI fails when they
disagree.

## Privacy notice

The page at `/privacy` shows the Heimdall API's own privacy notice, bundled as
`assets/privacy/privacy_notice.md`. The API owns the text: never edit the copy. When the API's notice
changes, copy it again from the API's `main` — the notice in force:

```bash
dart run tool/refresh_privacy_notice.dart "https://raw.githubusercontent.com/artur-rios/heimdall-api/main/docs/requirements/Privacy%20Notice.md"
```

## Public home, pricing and legal pages

The web image serves `/` (the home page), `/pricing`, `/legal`, `/terms`, `/privacy` and `/refunds` as plain HTML
pages of their own, beside the app, for the payment provider's review and for anyone without JavaScript. They are
not committed: `tool/build_static_pages.dart` writes them into `build/web/static-pages/` after the web build, from
the bundled Markdown (`assets/legal/`, `assets/privacy/`), the plans in `lib/features/welcome/domain/plans.dart`
and the product's words in `lib/features/welcome/domain/product.dart`, so a change to those reaches them with the
next build. The home page's design (its bands, widths, the app's colours, icons and mark) is in
`tool/src/static_pages.dart`, and its icons are SVG copies of the Material glyphs (`tool/src/material_icons.dart`),
held to Flutter's `Icons` by code point. It is Heimdall's only public page: the app has none of its own. Its
waiting-list form is sent by `tool/static_pages/waiting-list.js`, which shows the API's own messages, and its own
words when the API gives none or cannot be reached. The tests only read that script, so try a change to it in a browser (`docker build`, then the home page's
form) before merging.
The Dockerfile and `ci/build-web.sh` run it; to look at them locally:

```bash
flutter build web --release
dart run tool/build_static_pages.dart build/web http://localhost:8080
```

The pricing and home pages list each plan's limits and features (`lib/features/welcome/domain/plans.dart`) with
an empty slot per price, which their script (`tool/static_pages/pricing.js`) fills with the prices the API's
`GET /api/plans` gives, Moneta's; when it gives none, the slot stays empty. The pages hold no price of their own:
a price changes in Moneta's catalogue, never here. The script formats prices as `formatPrices` in
`lib/features/plans/domain/plan.dart` does (BRL, then USD, then any other currency): keep them in step.

`/` is also the address of the app's home screen, so a reload there loads the home page. Its script
(`tool/static_pages/home.js`) sends a tab that holds the app's session to `/login`, which takes it home; it names
the session's storage entry, and a test keeps that in step with `SecureTokenStore.webSessionEntry`. nginx redirects
`/index.html` to `/` and serves the shell to every other path as a file (see the Operations document, §5).

## Test

```bash
flutter test
```

CI runs `flutter test --coverage` and uploads `coverage/lcov.info` as an artifact; there is no coverage threshold.
There is no `integration_test/` directory: every test, including those that drive the router, is a `flutter test`.

CI runs the suite as four bundles side by side rather than one test file at a time, which is how the whole suite
runs fastest (`flutter test` compiles one entry point after another, whatever its concurrency):

```bash
dart run tool/test_bundles.dart build/test-bundles 4
flutter test --coverage --concurrency 4 build/test-bundles
```

The files of a bundle share one isolate, so a test that sets global state (mock preferences, a mock method channel,
`PageTitle`'s label) sets it in its own `setUp` and puts it back afterwards; `flutter test <file>` still runs a file
on its own.

The gate before every pull request is these three, passing:

```bash
dart format --set-exit-if-changed . && flutter analyze && flutter test
```

Tests are named `GivenSomeCondition_WhenSomeAction_ThenSomeOutput`, and each body is divided by
`// Given`, `// When`, and `// Then` comments. No test reaches the network: HTTP is stubbed through a
local Dio adapter, and controllers are tested against fake repositories. See the
[Testing Specification Document](docs/requirements/Testing%20Specification%20Document.md).

## Adding to the app

Copy the example named in each step and change what differs.

### A list screen

Example: scopes, `lib/features/scopes/presentation/scope_list_controller.dart` and `scope_list_screen.dart`.

1. In the domain, add the repository method that takes a query and returns an `envelope.Page<T>`.
2. Write a state class that implements `ListLoading`, `ListLoaded` and `ListFailed` (`lib/shared/paging/list_state.dart`)
   and a controller that extends `PagedListController<Query, Item, State>` (`lib/shared/paging/`). The engine
   owns paging, retry, stale-answer handling and the "unexpected response" failure; the controller only says how
   to `fetch` a page and how to build each state.
3. In the screen, put `ListFilters` above a `ListScaffold` (`lib/shared/widgets/list_scaffold.dart`), giving it the
   empty message and the rows. Pass a `ListForbidden` when only some roles may read the listing.
4. Register the route in `lib/app/router.dart`.
5. Test the controller against a fake repository and the screen with `pumpApp`; see
   `test/features/scopes/presentation/scope_list_controller_test.dart` and `scope_list_screen_test.dart`.

### A detail screen

Example: `lib/features/scopes/presentation/scope_detail_screen.dart`.

1. Wrap the screen in `AppShell` and give it `hasUnsavedChanges` when it has an edit mode or a form; the route's
   `onExit: confirmLeaveWithUnsavedChanges` then asks "Discard your changes?" (`lib/shared/forms/`) before Back,
   a link or a sign-out leaves it. A screen that returns somewhere specific passes `onReturn`.
2. Show a save result or a refusal with `Notice` (`lib/shared/widgets/notice.dart`), never a private copy.
3. For deletion, use `DeleteActions` (`lib/shared/widgets/delete_actions.dart`). It carries the logical and the
   permanent delete and the shared destructive-confirm dialog (`showConfirm`), so every record says the same thing.

### A test

Example: `test/features/scopes/presentation/scope_list_screen_test.dart`.

- Name it `GivenSomeCondition_WhenSomeAction_ThenSomeOutput` with `// Given`, `// When` and `// Then` sections.
- Build the world with the helpers in `test/support/`: `pumpApp` pumps a screen or a router inside a window and
  a session; `testApiJwt` and `testJwt` mint tokens; `StubAdapter` stands in for the network in repository tests;
  the session's expiry timer is already made idle by `pumpApp` and `testContainer`, so no real timer is left
  pending. A new helper that two test files need goes in `test/support/`.
- Accessibility checks (labels, tap targets, large text) live in `test/a11y/accessibility_test.dart`.

### Shared or feature widget

A widget used by one feature lives in that feature's `presentation/widgets/` (see
`lib/features/home/presentation/widgets/`). When a second feature needs it, move it to `lib/shared/widgets/` and
give it no feature knowledge — pass in what differs, as `Notice` and `ListForbidden` do. Copying a private widget
into a second feature is how six `_Notice` copies appeared.

## Branching model

```
feature/<name> ─┐
fix/<name> ─────┴─▶ develop ──▶ release/x.y.z ──▶ main  (tag vx.y.z)
```

| Branch | Cut from | Merges into | How |
|---|---|---|---|
| `feature/<name>`, `fix/<name>` | `develop` | `develop` | Pull request, squash or merge. The branch is deleted on merge. |
| `release/x.y.z` | `develop` | `main` | Pull request. **Never merged by hand** — see below. |
| `develop`, `main` | — | — | Protected: no direct pushes, no force pushes, no deletion. |

Names are lowercase: letters, digits, `.`, `_` and `-`. A `release/` branch is a snapshot of
`develop` and carries no commits of its own: a fix for a release lands on `develop` through a
`fix/` branch and a new release branch is cut.

The `branch-policy` check, run by Jenkins, checks all of this on every pull request and is a required check
on `develop` and `main`.

Each use case ships on its own `feature/` branch, issue and pull request into `develop` — see the
[Development Workflow Document](docs/requirements/Development%20Workflow%20Document.md) for the
issue status and testing gate it follows.

## Commits and the changelog

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) with a lowercase subject, e.g.
`feat(ui-09): manage two-factor authentication` or `fix: route the web build on the path, not the hash`.

Record every change a user of the app would notice under `## [Unreleased]` in [CHANGELOG.md](./CHANGELOG.md), in
the same pull request that makes it.

## Versioning

Heimdall UI follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). For an application, what a version
number promises is about the people who use it and the people who build and deploy it: the screens and flows users
rely on, the data the app keeps on a device, the configuration it is built with, and the Heimdall API it works
against.

- **Major** — a release that breaks something users or operators rely on. A screen or flow is removed, or works so
  differently that people have to relearn it; the session or other state stored on a device is no longer read, so
  everyone is signed out or loses settings; a build argument or `--dart-define` value is renamed, removed or
  becomes required; the app stops working against a Heimdall API release the previous version supported, or drops
  a target platform. Its entry in [CHANGELOG.md](./CHANGELOG.md) carries an `### Upgrading from <X>.x to <Y>.0`
  section saying what to change.
- **Minor** — new capabilities that leave existing ones working as before: a new screen or use case, a new
  optional configuration value whose default keeps the previous behaviour, support for something the API added.
- **Patch** — fixes with no new capability: a defect, a layout or wording correction, a dependency update.

The release version is the name of the release branch: `release/1.4.0` is deployed
as the image tag `1.4.0-<short commit>`, which is what the yggdrasil console shows, and when it reaches
production Jenkins tags the merge `v1.4.0` and creates the release of that name. The `branch-policy` check
refuses a release branch whose version already has a tag.

The app also shows the version in the footer of every screen, so it is written in the source too, in two places
that must agree with the release branch's name:

- `version:` in `pubspec.yaml`, which Flutter also compiles in as the build name (the Android `versionName`, the
  Windows file version, the web build's `version.json`);
- `appVersion` in `lib/app/app_version.dart`, which is what the footer shows.

Both are set in the pull request that finalizes the changelog (see [Releasing](#releasing)). A test fails when
either disagrees with the newest release heading in CHANGELOG.md, and the `branch-policy` check refuses a
`release/x.y.z → main` pull request whose `pubspec.yaml` does not say `x.y.z`. Releases up to `v1.5.1` were
built with Flutter's template value `1.0.0+1` in `pubspec.yaml`.

## Releasing

Four environments, listed in the README's [Environments](./README.md#environments): `local` is the
developer's own machine, deployed by hand; `development`, `homologation` and `production` share one
VPS and are deployed by Jenkins.

| Event | Deploys to |
|---|---|
| Push to `develop` (every merged pull request) | **development** — left stopped if it was stopped |
| Push of a `release/x.y.z` branch | **homologation** — likewise |
| Pull request `release/x.y.z → main` with every check green | **production**, then merge and tag |

Development and homologation are **on demand**: they run only while somebody uses them, and a deploy
does not start a stopped one. To try a merge or a release candidate, turn the environment on, on
the VPS — `scripts/ygg.sh env start development` (or `homologation`) — and off again with
`scripts/ygg.sh env stop <environment>` when done. It is then at `https://heimdall-dev.example.com`
(`-hml` for homologation), `example.com` standing for the real domain. heimdall-api is deployed to
the same environments, and the UI calls the one beside it.

Before cutting the release, finalize [CHANGELOG.md](./CHANGELOG.md) on `develop` through a normal `feature/` or
`fix/` pull request, since the release branch can carry no commits of its own: rename `## [Unreleased]` to
`## [1.4.0] - <yyyy-mm-dd>` above a fresh, empty `## [Unreleased]`, update the compare links at the bottom, and set
`1.4.0` as `version:` in `pubspec.yaml` and as `appVersion` in `lib/app/app_version.dart`.

1. `git switch develop && git pull && git switch -c release/1.4.0 && git push -u origin release/1.4.0`
   — Jenkins deploys the branch to **homologation**. Start homologation to check the release there
   before step 2.
2. Open a pull request `release/1.4.0 → main`.
3. When every check on the pull request passes, Jenkins deploys to **production**. On
   success it sets the `deploy/production` status, merges the pull request with a merge commit,
   creates the tag `v1.4.0`, builds the release files (web, Linux and Android from Jenkins, Windows
   from the `Release Windows` workflow on GitHub), publishes the release `v1.4.0`, and deletes the
   release branch.
4. If the production deploy fails, Jenkins rolls back to the previous image and the pull request
   stays open. Fix on `develop`, then cut a new release.

The release's notes are generated from the pull requests merged since the previous tag;
CHANGELOG.md is the curated record.

Follow a release in the **yggdrasil console** (`https://yggdrasil.<domain>`, or the Android app).
The system card shows each environment — development, homologation, production — with this
application's version, commit, deploy time and health in it; a stopped on-demand environment shows
as *Stopped*, not as a problem.

The repository owner can bypass these rules. That is for emergencies, not for routine work.

## Where this is deployed from

Deployment is managed by [yggdrasil](https://github.com/artur-rios/yggdrasil). This repository is
the application `heimdall-ui` in its `catalog.yaml`, which is what gives it:
- its Jenkins deploy job, and its place in each of the catalog's environments (`local`,
  `development`, `homologation`, `production`)
- its GitHub rulesets and required checks (the catalog's `checks`)
- its health probe (`/healthz`) and its place in the console

It exposes no metrics, so the catalog gives it no Prometheus scrape target.

If a required check is renamed or added here, update the catalog entry, then run
`python github/rulesets.py heimdall-ui` in yggdrasil.

The build arguments of the VPS environments (`HEIMDALL_API_BASE_URL`, `HEIMDALL_GOOGLE_CLIENT_ID`,
`HEIMDALL_SCOPE_ID`) and the host Traefik serves the UI at (`UI_HOST`) live on the VPS in
`/etc/yggdrasil/<environment>/heimdall-ui.env`. A new `--dart-define` needs adding there, to
yggdrasil's `stacks/heimdall-ui.yml` and to the `Dockerfile`.
