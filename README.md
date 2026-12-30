# Heimdall UI

The Flutter front-end for the [Heimdall API](https://github.com/artur-rios/heimdall-api).

The Heimdall documentation site has an [Application section](https://docs.artur-rios.tech/heimdall-docs/docs/application/)
for this interface.

## Overview

Heimdall UI is the interface over Heimdall, a centralized identity-management API with scope-based
multi-tenancy. It covers every use case the API exposes — signing in, answering a second factor,
recovering a password, verifying an address, managing your own profile, and administering scopes,
persons, applications, scope permissions, and Google users.

One codebase ships to four targets:

| Target | Output |
| --- | --- |
| **Web** | A static bundle that runs in any modern browser |
| **Windows** | A desktop application |
| **Linux** | A desktop application |
| **Android** | An APK or App Bundle |

What each person sees follows their role — **System Admin** (governs everything), **Scope Admin**
(governs the scopes they own), and **User** (their own account only). This is a usability decision,
not a security one: the API remains the sole authority on what anyone may actually do.

## Documentation

The specification lives in [`docs/requirements`](docs/requirements), and the same documents are also published in the
[Application section](https://docs.artur-rios.tech/heimdall-docs/docs/application/) of the Heimdall documentation site:

- [Vision Document](docs/requirements/Vision%20Document.md) — why the interface exists, who it
  serves, and what success looks like.
- [System Requirements Document](docs/requirements/System%20Requirements%20Document.md) — functional
  and non-functional requirements, the screen inventory, and the authorization matrix.
- [Use Case Specification Document](docs/requirements/Use%20Case%20Specification%20Document.md) —
  UI-01 … UI-51 with their flows, each traced to the API use cases it consumes.
- [Technology Stack Document](docs/requirements/Technology%20Stack%20Document.md) — every technology
  and version, and how the API client is generated.
- [Testing Specification Document](docs/requirements/Testing%20Specification%20Document.md) — how
  each use case is tested.
- [Development Workflow Document](docs/requirements/Development%20Workflow%20Document.md) — how a use
  case goes from backlog to merged.
- [Operations & Infrastructure Document](docs/requirements/Operations%20%26%20Infrastructure%20Document.md) —
  configuration, prerequisites, and building for each target.

The design this repository was built from is at
[`docs/superpowers/specs`](docs/superpowers/specs), and its implementation plan at
[`docs/superpowers/plans`](docs/superpowers/plans).

## Prerequisites

- **Dart 3.13.5+ (Flutter 3.50.0+)**, on the stable channel. `pubspec.yaml` requires `sdk: ^3.13.5`, so a Flutter
  that bundles an older Dart fails `flutter pub get`.
- **Web** — a Chromium-based browser for `flutter run -d chrome`.
- **Windows** — Visual Studio (or Build Tools) with the *Desktop development with C++* workload
  **and the C++ ATL component**. Without ATL the build fails on `atlstr.h`, which
  `flutter_secure_storage_windows` includes.
- **Linux** — `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`,
  `libstdc++-12-dev`, and `libsecret-1-dev`. The last is `flutter_secure_storage_linux`'s own
  dependency rather than part of Flutter's generic desktop list, and the build fails without it.
- **Android** — the Android SDK including `cmdline-tools`, the API 37 platform
  (`sdkmanager --install "platforms;android-37.0"`), accepted SDK licences (`flutter doctor
  --android-licenses`), and JDK 17. The app sets `compileSdk = 37` because `flutter_secure_storage`
  11 requires its consumers to, which is one level above Flutter's own default.

```bash
flutter doctor
```

## Install

```bash
git clone https://git.techcraftsmen.net/artur-rios/heimdall-ui.git
```

```bash
flutter pub get
```

## Configure

Configuration is supplied at build time. Nothing is read from a file at runtime.

| Key | Required | Default |
| --- | --- | --- |
| `HEIMDALL_API_BASE_URL` | In any real deployment | `http://localhost:8080` — the local heimdall-api |
| `HEIMDALL_GOOGLE_CLIENT_ID` | Only for Google Sign-In | unset — the Google control is hidden |
| `HEIMDALL_SCOPE_ID` | Only when no calling application supplies one | unset — see below |

A release build of the Windows, Linux or Android app refuses to start unless `HEIMDALL_API_BASE_URL`
is an `https://` address; only `http://localhost` and `http://127.0.0.1` are let through in the clear.
It then shows a screen saying why, and writes the same line to the log.

### The target scope

Heimdall UI is opened by the applications that use Heimdall's services, and the scope being entered
is theirs to name — there is no screen here that asks for it, and no endpoint an anonymous caller
could list scopes from. On the web the calling application names the scope's `PublicId` in the
**URL** it sends the user to, as the `scope` query parameter, on any route:

```text
https://heimdall.example.com/login?scope=<scope-public-id>
```

At start-up the UI checks that the value is a GUID, copies it into its own **session storage**
(`heimdall.scopeId`), and removes it from the address bar. A value that is not a GUID is ignored and
removed. Session storage rather than a cookie: it is scoped to the tab, so two tabs can act in two
scopes; it is never attached to a request, so the scope cannot become a header the API did not ask
for; and it dies with the tab, so a scope does not outlive the visit on a shared machine. It is read
on every use, so opening the UI again with another `scope` changes it.

> [!IMPORTANT]
> Host the calling application on its own origin, never on the UI's (same scheme, host and port).
> Script on the UI's origin can read everything the UI keeps in the browser, the session token
> included, so a flaw in a co-hosted caller would become a flaw in Heimdall UI.

A caller that already shares the UI's origin may still write the value itself, as earlier versions
required; it keeps working, and is held to the same rule (a value that is not a GUID is ignored), but
move to the URL and to an origin of the caller's own:

```js
sessionStorage.setItem('heimdall.scopeId', '<scope-public-id>');
```

`HEIMDALL_SCOPE_ID` is the fallback for a build with no such caller — the desktop and Android
targets, or a web build opened directly.

```bash
flutter run --dart-define=HEIMDALL_API_BASE_URL=https://heimdall.example.com
```

Or keep them in `config/local.json`, which is git-ignored. Start from the tracked template, which
holds the local values:

```bash
cp config/local.json.example config/local.json
```

```bash
flutter run --dart-define-from-file=config/local.json
```

### Environments

The UI runs in the same four environments as heimdall-api. It has no env file of its own: a deployed
build's values are build arguments, kept with heimdall-api's in yggdrasil's env files on the VPS
(`/etc/yggdrasil/<environment>/heimdall-ui.env`). `example.com` stands for the real domain.

| Environment | Where | Deployed by | UI at | `HEIMDALL_API_BASE_URL` |
| --- | --- | --- | --- | --- |
| `local` | The developer's Windows machine, Docker Desktop | By hand — `flutter run`, or yggdrasil's `scripts/deploy.sh local heimdall-ui ...` | `http://localhost:8081` | `http://localhost:8080`, the local heimdall-api (`config/local.json.example`) |
| `development` | The VPS, on demand | Jenkins, on every push to `develop` | `https://heimdall-dev.example.com` | `https://heimdall-dev.example.com` — same origin |
| `homologation` | The VPS, on demand | Jenkins, on every push of a `release/x.y.z` branch | `https://heimdall-hml.example.com` | `https://heimdall-hml.example.com` — same origin |
| `production` | The VPS, always on | Jenkins, on a green `release/x.y.z → main` pull request | `https://heimdall.example.com` | `https://heimdall.example.com` — same origin |

On the VPS the API base URL is the UI's own origin: Traefik routes `/api/` on the UI's host to that
environment's heimdall-api, so the browser makes no cross-origin request and the API needs no CORS
entry. Locally the UI and the API are two origins, so heimdall-api's `docker/local.env.example` lists
`http://localhost:8081` in `HEIMDALL_CORS_ALLOWED_ORIGINS`. Development and homologation run only
while they are used: `scripts/ygg.sh env start <environment>` on the VPS turns one on.

## Run

```bash
flutter run -d chrome --web-port 8081 --dart-define-from-file=config/local.json
```

`--web-port 8081` gives the page the origin the local heimdall-api allows by CORS
(`http://localhost:8081`); stop a local heimdall-ui container first, which serves on the same port.

```bash
flutter run -d windows --dart-define-from-file=config/local.json
```

```bash
flutter run -d linux --dart-define-from-file=config/local.json
```

```bash
flutter run -d android --dart-define-from-file=config/local.json
```

## Build

```bash
flutter build web --release --dart-define=HEIMDALL_API_BASE_URL=https://heimdall.example.com
```

```bash
flutter build windows --release --dart-define=HEIMDALL_API_BASE_URL=https://heimdall.example.com
```

```bash
flutter build linux --release --dart-define=HEIMDALL_API_BASE_URL=https://heimdall.example.com
```

```bash
flutter build apk --release --dart-define=HEIMDALL_API_BASE_URL=https://heimdall.example.com
```

| Target | Artifact |
| --- | --- |
| Web | `build/web` — a static bundle; the host must fall back to `index.html` for deep links |
| Windows | `build/windows/x64/runner/Release` |
| Linux | `build/linux/x64/release/bundle` |
| Android | `build/app/outputs/flutter-apk` |

**Signing the Android release.** The release APK is signed with a keystore held outside the repository. The Gradle
build reads these environment variables, or `android/key.properties` (git-ignored, for a local build; CI passes the
secrets as environment variables) with the keys in the last column:

| Variable | Meaning | `key.properties` key |
| --- | --- | --- |
| `HEIMDALL_UI_KEYSTORE_PATH` | The keystore file, absolute or relative to `android/` | `storeFile` |
| `HEIMDALL_UI_KEYSTORE_PASSWORD` | The keystore password | `storePassword` |
| `HEIMDALL_UI_KEY_ALIAS` | The key's alias | `keyAlias` |
| `HEIMDALL_UI_KEY_PASSWORD` | The key's password; defaults to the keystore password | `keyPassword` |

With none of them set, the release build signs with the **debug key** and prints a warning, which a plain
`flutter build apk --release` shows too: that APK is for testing only and must not be distributed. Setting some of
the first three but not all, or naming a keystore that does not exist, fails the release build (a debug build is not
affected).

A release is built by Jenkins (`ci/release-build.sh`), which reads the same values from the Jenkins credentials
`heimdall-ui-android-keystore` (the keystore, base64-encoded), `heimdall-ui-android-keystore-password`,
`heimdall-ui-android-key-alias` and `heimdall-ui-android-key-password`, bound to that build alone. Without the
keystore it still builds, warns, and names the file `heimdall-ui-android-<version>-debug-signed.apk`. The release
carries the web bundle, the Linux bundle and the Android package from Jenkins, and the Windows build from the
`Release Windows` workflow on the GitHub copy.

## Container image (web)

`Dockerfile` builds the web target into a production image: a pinned Flutter SDK (3.50.4, the
version CI uses) compiles `build/web`, and `nginxinc/nginx-unprivileged:alpine` serves it as a
non-root user on port **8080**, with a deep-link fallback to `index.html` and a `/healthz` probe.
`/` (the home page), `/pricing`, `/legal`, `/terms`, `/privacy` and `/refunds` are plain HTML pages of their own,
written from the product's words, the bundled legal texts and the plans at build time (see CONTRIBUTING.md), so
they read without JavaScript; the plans' prices, in BRL and USD, come from the API alone, which the pages' script
fetches, so a page holds no price of its own. The home page is Heimdall's public
page, in the app's design: it says what Heimdall is and does, shows the plans, takes the waiting list's form, which
its script sends to the API, says who sells Heimdall and how to reach them, and links **Sign in** (`/login`). A tab
that holds the app's session is sent on to `/login`, and so home, and the installed web app starts at `/login`.
The app has no public page of its own: `/welcome`, where it was, redirects to `/`.
The server configuration is [`docker/nginx.conf`](docker/nginx.conf). It expects TLS to be
terminated in front of it. It sends an enforced Content-Security-Policy whose `connect-src` names the
API's origin, taken from `HEIMDALL_API_BASE_URL` at build time, and asks for no Referer from the
password reset and verification pages. A proxy in front can replace that header: behind yggdrasil's
Traefik it does, and those pages rely on their token being removed from the address as the page
starts. See the Operations document's *Security headers*.

| Build argument | Required | Meaning |
| --- | --- | --- |
| `HEIMDALL_API_BASE_URL` | Yes — the build fails without it, or when it is not an absolute `http(s)` URL | The Heimdall API root the app calls; its origin is allowed by the Content-Security-Policy |
| `HEIMDALL_GOOGLE_CLIENT_ID` | No | Google OAuth client id; empty hides Google Sign-In |
| `HEIMDALL_SCOPE_ID` | No | Fallback scope when no calling application supplies one — see [The target scope](#the-target-scope) |
| `FLUTTER_VERSION` / `FLUTTER_SHA256` | No | Override the SDK; pass both together (checksums are in Flutter's `releases_linux.json`) |

```bash
docker build -t heimdall-ui:web \
  --build-arg HEIMDALL_API_BASE_URL=https://heimdall-api.example.com \
  --build-arg HEIMDALL_GOOGLE_CLIENT_ID=1234567890-abc.apps.googleusercontent.com \
  --build-arg HEIMDALL_SCOPE_ID=00000000-0000-0000-0000-000000000001 \
  .
docker run --rm -p 8080:8080 heimdall-ui:web
```

> [!WARNING]
> The build arguments become `--dart-define` values, which are compiled into the JavaScript bundle
> and readable by anyone who loads the page. They are public. Never pass a secret as a build
> argument. Because the values are baked in, each environment needs its own image build — yggdrasil
> builds one per environment and tags it `<environment>-<version>`.

## Use case status

Delivery tracker for the use cases in the
[Use Case Specification Document](docs/requirements/Use%20Case%20Specification%20Document.md), plus
the platform work that is not itself a use case. Each one ships on its own branch, issue, and pull
request — see the
[Development Workflow Document](docs/requirements/Development%20Workflow%20Document.md).

The same work is on the public board at
[Heimdall UI Delivery](https://github.com/users/artur-rios/projects/11), which carries the
`Todo → In Progress → Testing → Done` status of every issue. This table is the at-a-glance summary;
the board is where an item's status changes as it moves.

**Legend:** ✅ done and merged &nbsp;·&nbsp; 🚧 in progress &nbsp;·&nbsp; ⬜ not started

### Authentication & Session

| Use case | Status | Issue |
| --- | --- | --- |
| UI-01: Login | ✅ | [#1](https://github.com/artur-rios/heimdall-ui/issues/1) |
| UI-02: Complete two-factor challenge at login | ✅ | [#2](https://github.com/artur-rios/heimdall-ui/issues/2) |
| UI-02 amendment: Send a new second-factor code | ✅ | [#122](https://github.com/artur-rios/heimdall-ui/issues/122) |
| UI-03: Request password recovery | ✅ | [#3](https://github.com/artur-rios/heimdall-ui/issues/3) |
| UI-04: Reset password | ✅ | [#4](https://github.com/artur-rios/heimdall-ui/issues/4) |
| UI-05: Verify email and resend verification | ✅ | [#5](https://github.com/artur-rios/heimdall-ui/issues/5) |
| UI-06: Sign in and sign out with Google | ✅ | [#6](https://github.com/artur-rios/heimdall-ui/issues/6) |
| UI-07: Guard routes by session and role | ✅ | [#7](https://github.com/artur-rios/heimdall-ui/issues/7) |
| UI-30: Use a restricted session | ✅ | [#103](https://github.com/artur-rios/heimdall-ui/issues/103) |

### Profile & Security

| Use case | Status | Issue |
| --- | --- | --- |
| UI-08: View and edit own profile | ✅ | [#8](https://github.com/artur-rios/heimdall-ui/issues/8) |
| UI-09: Manage two-factor authentication | ✅ | [#9](https://github.com/artur-rios/heimdall-ui/issues/9) |
| UI-33: Restrict processing of my account | ✅ | [#125](https://github.com/artur-rios/heimdall-ui/issues/125) |

### Scope Management

| Use case | Status | Issue |
| --- | --- | --- |
| UI-10: Browse and search scopes | ✅ | [#10](https://github.com/artur-rios/heimdall-ui/issues/10) |
| UI-11: Create a scope | ✅ | [#11](https://github.com/artur-rios/heimdall-ui/issues/11) |
| UI-12: View and update a scope | ✅ | [#12](https://github.com/artur-rios/heimdall-ui/issues/12) |
| UI-13: Delete a scope, logically and permanently | ✅ | [#13](https://github.com/artur-rios/heimdall-ui/issues/13) |
| UI-14: Manage scope owners | ✅ | [#14](https://github.com/artur-rios/heimdall-ui/issues/14) |
| UI-15: Toggle Google Sign-In for a scope | ✅ | [#15](https://github.com/artur-rios/heimdall-ui/issues/15) |
| UI-31: Configure a scope's sign-in and sign-up | ✅ | [#121](https://github.com/artur-rios/heimdall-ui/issues/121) |
| UI-35: Manage a scope's pending registrations | ✅ | [#137](https://github.com/artur-rios/heimdall-ui/issues/137) |
| UI-39: Answer scope owner invitations | ✅ | — |

### Person Management

| Use case | Status | Issue |
| --- | --- | --- |
| UI-16: Browse and search persons in a scope | ✅ | [#16](https://github.com/artur-rios/heimdall-ui/issues/16) |
| UI-17: Create a person | ✅ | [#17](https://github.com/artur-rios/heimdall-ui/issues/17) |
| UI-18: View and update a person | ✅ | [#18](https://github.com/artur-rios/heimdall-ui/issues/18) |
| UI-19: Delete a person, logically and permanently | ✅ | [#19](https://github.com/artur-rios/heimdall-ui/issues/19) |
| UI-36: Send account emails to a person | ✅ | [#138](https://github.com/artur-rios/heimdall-ui/issues/138) |
| UI-38: List System Admins | ✅ | [#149](https://github.com/artur-rios/heimdall-ui/issues/149) |

### Application Management

| Use case | Status | Issue |
| --- | --- | --- |
| UI-20: Browse applications in a scope | ✅ | [#20](https://github.com/artur-rios/heimdall-ui/issues/20) |
| UI-21: Create an application | ✅ | [#21](https://github.com/artur-rios/heimdall-ui/issues/21) |
| UI-22: View and update an application | ✅ | [#22](https://github.com/artur-rios/heimdall-ui/issues/22) |
| UI-23: Delete an application, logically and permanently | ✅ | [#23](https://github.com/artur-rios/heimdall-ui/issues/23) |
| UI-37: Manage an application's credentials | ✅ | [#139](https://github.com/artur-rios/heimdall-ui/issues/139) |
| UI-51: Let an application send registration invitations | ✅ | — |

### Scope Permission Management

| Use case | Status | Issue |
| --- | --- | --- |
| UI-24: Browse scope permissions | ✅ | [#24](https://github.com/artur-rios/heimdall-ui/issues/24) |
| UI-25: Create a scope permission | ✅ | [#25](https://github.com/artur-rios/heimdall-ui/issues/25) |
| UI-26: View and update a scope permission | ✅ | [#26](https://github.com/artur-rios/heimdall-ui/issues/26) |
| UI-27: Delete a scope permission, logically and permanently | ✅ | [#27](https://github.com/artur-rios/heimdall-ui/issues/27) |

### Google Users

| Use case | Status | Issue |
| --- | --- | --- |
| UI-28: Browse and view Google users | ✅ | [#28](https://github.com/artur-rios/heimdall-ui/issues/28) |
| UI-29: Delete a Google user, logically and permanently | ✅ | [#29](https://github.com/artur-rios/heimdall-ui/issues/29) |

### Data Subject Erasure

| Use case | Status | Issue |
| --- | --- | --- |
| UI-32: Review outstanding erasure requests | ✅ | [#123](https://github.com/artur-rios/heimdall-ui/issues/123) |

### Audit

| Use case | Status | Issue |
| --- | --- | --- |
| UI-34: Review the audit trail | ✅ | [#136](https://github.com/artur-rios/heimdall-ui/issues/136) |

### Registration & Invitations

| Use case | Status | Issue |
| --- | --- | --- |
| UI-40: About | ✅ | [#227](https://github.com/artur-rios/heimdall-ui/issues/227) |
| UI-41: Registration settings | ✅ | [#227](https://github.com/artur-rios/heimdall-ui/issues/227) |
| UI-42: Registration invitations | ✅ | [#227](https://github.com/artur-rios/heimdall-ui/issues/227) |
| UI-43: Sign up to a scope by invitation | ✅ | [#227](https://github.com/artur-rios/heimdall-ui/issues/227) |
| UI-44: Sign up to Heimdall by invitation | ✅ | [#227](https://github.com/artur-rios/heimdall-ui/issues/227) |

### Public page & Waiting list

| Use case | Status | Issue |
| --- | --- | --- |
| UI-45: Public page and waiting list | ✅ | — |
| UI-46: Waiting list | ✅ | — |

### Customer accounts

| Use case | Status | Issue |
| --- | --- | --- |
| UI-47: Sign up as a customer | ✅ | — |
| UI-48: Billing | ✅ | — |
| UI-49: Checkout (withdrawn; the checkout is Moneta's own hosted page) | ✅ | — |
| UI-50: Customer accounts | ✅ | — |

### Platform

Not use cases, tracked separately.

| Item | Status | Issue |
| --- | --- | --- |
| P-01: Project scaffolding and initial infrastructure | ✅ | [#30](https://github.com/artur-rios/heimdall-ui/issues/30) |
| P-02: Generated API client and specification drift check | ✅ | [#31](https://github.com/artur-rios/heimdall-ui/issues/31) |
| P-03: Multi-platform build and release pipelines | ✅ | [#32](https://github.com/artur-rios/heimdall-ui/issues/32) |
| P-04: API health and diagnostics screen (removed; the yggdrasil console shows it) | ✅ | [#33](https://github.com/artur-rios/heimdall-ui/issues/33) |

The sign-in and home screens exist as part of P-01, so the shell is reachable at all. UI-01 and UI-07
complete them with their alternative flows; every other screen arrives with its own use case, and
until then an unknown route says so plainly rather than throwing.

## Changelog

Notable changes in each release are recorded in [CHANGELOG.md](./CHANGELOG.md).

## Contributing

The project structure, regenerating the API client, running the tests, the branching model and the release process
are described in [CONTRIBUTING.md](./CONTRIBUTING.md).

The GitHub repository is a read-only mirror for the real, open-source code of heimdall-ui. Its home is Forgejo, at
https://git.techcraftsmen.net/artur-rios/heimdall-ui. If you want to contribute, e-mail me at arturdev@duck.com.

## Legal

This project is licensed under the [Artur Rios Attribution License](LICENSE). It is free and open source: you may view, use, fork, modify, and extend it, provided you credit the author, Artur Rios, with a link to [artur-rios.tech](https://artur-rios.tech) or [github.com/artur-rios](https://github.com/artur-rios).

Copyright (c) 2026 Artur Rios.
