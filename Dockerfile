# syntax=docker/dockerfile:1
# check=skip=FromPlatformFlagConstDisallowed
#
# Production image for the Flutter web build of Heimdall UI.
#
#   docker build -t heimdall-ui \
#     --build-arg HEIMDALL_API_BASE_URL=https://heimdall-api.example.com .
#
# Every HEIMDALL_* build argument is compiled into main.dart.js and is readable
# by anyone who loads the page. Never pass a secret as a build argument.

# ---------------------------------------------------------------------------
# Build stage: a pinned Flutter SDK compiles the web bundle.
#
# The SDK comes from Flutter's official release archive rather than
# ghcr.io/cirruslabs/flutter, because that image publishes no tag for 3.50.1
# (its newest versioned tag is 3.44.0). The archive is x64-only, and the output
# is platform-independent static files, so this stage always runs as amd64.
# ---------------------------------------------------------------------------
FROM --platform=linux/amd64 debian:13.8-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS build

# Keep in step with FLUTTER_VERSION and FLUTTER_SHA256 in ci/flutter-env.sh (and
# FLUTTER_VERSION in .github/workflows/release-windows.yml). FLUTTER_SHA256 is the
# archive's checksum from
# https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json;
# override it together with FLUTTER_VERSION (Renovate bumps the version, not the checksum).
# renovate: datasource=github-tags depName=flutter/flutter versioning=regex:^(?<major>\d+)\.(?<minor>\d+)\.(?<patch>\d+)$
ARG FLUTTER_VERSION=3.50.1
ARG FLUTTER_SHA256=4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --shell /bin/bash flutter \
 && install -d -o flutter -g flutter /opt/flutter

USER flutter
ENV CI=true \
    FLUTTER_ROOT=/opt/flutter \
    PUB_CACHE=/home/flutter/.pub-cache \
    PATH=/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:$PATH

RUN curl --fail --silent --show-error --location --retry 3 -o /tmp/flutter.tar.xz \
      "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
 && echo "$FLUTTER_SHA256  /tmp/flutter.tar.xz" | sha256sum -c - \
 && tar -xJf /tmp/flutter.tar.xz -C /opt \
 && rm /tmp/flutter.tar.xz \
 && flutter config --no-analytics --no-cli-animations \
 && dart --disable-analytics \
 && flutter precache --web \
 && flutter --version

WORKDIR /home/flutter/app

# Dependencies first, so source-only changes reuse the resolved packages.
COPY --chown=flutter:flutter pubspec.yaml pubspec.lock ./
COPY --chown=flutter:flutter packages/heimdall_api_client/pubspec.yaml packages/heimdall_api_client/
RUN flutter pub get --enforce-lockfile

COPY --chown=flutter:flutter . .

# One argument per --dart-define read by lib/core/config/app_config.dart.
#   HEIMDALL_API_BASE_URL      required - the Heimdall API root.
#   HEIMDALL_GOOGLE_CLIENT_ID  optional - empty hides Google Sign-In.
#   HEIMDALL_SCOPE_ID          optional - fallback scope when no calling
#                              application supplies one.
#   HEIMDALL_BILLING_PROVIDER  optional - empty or `paddle`; must agree
#                              with the API's: empty here, Subscribe
#                              reaches /checkout, which says it isn't
#                              set up.
#   HEIMDALL_PADDLE_CLIENT_TOKEN, HEIMDALL_PADDLE_ENVIRONMENT
#                              optional - the provider's public client token
#                              and `sandbox` or `production`.
ARG HEIMDALL_API_BASE_URL
ARG HEIMDALL_GOOGLE_CLIENT_ID=
ARG HEIMDALL_SCOPE_ID=
ARG HEIMDALL_BILLING_PROVIDER=
ARG HEIMDALL_PADDLE_CLIENT_TOKEN=
ARG HEIMDALL_PADDLE_ENVIRONMENT=

# The server configuration's Content-Security-Policy lets the page connect to
# the API's origin, which is taken from the same argument. Only an absolute
# http(s) URL with a plain host name yields one, so nothing else can reach the
# configuration; anything else fails the build here, before compiling.
RUN api_origin="$(printf '%s' "$HEIMDALL_API_BASE_URL" \
      | sed -nE 's#^(https?://[A-Za-z0-9.-]+(:[0-9]+)?)(/[^[:space:]]*)?$#\1#p')"; \
    if [ -z "$api_origin" ]; then \
      echo "HEIMDALL_API_BASE_URL must be an absolute http(s) URL" >&2; exit 1; \
    fi; \
    sed "s#@HEIMDALL_API_ORIGIN@#${api_origin}#" docker/nginx.conf > /home/flutter/nginx.conf

# An empty HEIMDALL_API_BASE_URL would override the app's localhost default
# with "", so a production image refuses to build without one.
# tool/build_static_pages.dart then writes the public home, pricing, About and
# legal pages into build/web/static-pages, which nginx serves at /, /pricing,
# /about, /legal, /terms, /privacy and /refunds; the pricing page reads its prices
# from the same API.
# --no-web-resources-cdn bundles CanvasKit and Roboto into build/web. Text that
# Roboto has no glyphs for (emoji, CJK, Arabic...) still makes the engine fetch
# Noto fallback fonts from fonts.gstatic.com, which the Content-Security-Policy
# in docker/nginx.conf allows. The static pages load that Roboto from
# assets/fonts/fallback/ (tool/src/static_pages.dart, bundledRobotoPath), so
# the build fails if a Flutter release puts it anywhere else.
RUN test -n "$HEIMDALL_API_BASE_URL" \
      || { echo "HEIMDALL_API_BASE_URL build argument is required" >&2; exit 1; } \
 && flutter build web --release --no-web-resources-cdn \
      --dart-define=HEIMDALL_API_BASE_URL=${HEIMDALL_API_BASE_URL} \
      --dart-define=HEIMDALL_GOOGLE_CLIENT_ID=${HEIMDALL_GOOGLE_CLIENT_ID} \
      --dart-define=HEIMDALL_SCOPE_ID=${HEIMDALL_SCOPE_ID} \
      --dart-define=HEIMDALL_BILLING_PROVIDER=${HEIMDALL_BILLING_PROVIDER} \
      --dart-define=HEIMDALL_PADDLE_CLIENT_TOKEN=${HEIMDALL_PADDLE_CLIENT_TOKEN} \
      --dart-define=HEIMDALL_PADDLE_ENVIRONMENT=${HEIMDALL_PADDLE_ENVIRONMENT} \
 && { test -f "build/web/assets/fonts/fallback/Roboto-Regular.ttf" \
      || { echo "the bundled Roboto the static pages load is missing" >&2; exit 1; }; } \
 && dart run tool/build_static_pages.dart build/web "$HEIMDALL_API_BASE_URL"

# ---------------------------------------------------------------------------
# Runtime stage: static files behind unprivileged nginx on port 8080.
# ---------------------------------------------------------------------------
FROM nginxinc/nginx-unprivileged:1.31.7-alpine@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e

COPY --from=build /home/flutter/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /home/flutter/app/build/web /usr/share/nginx/html

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1
