# syntax=docker/dockerfile:1.10
FROM ubuntu:24.04 AS builder

ARG API_BASE_URL=https://prod-api.cp.2a-logistic.com/api
ARG MEDIA_BASE_URL=https://prod-api.cp.2a-logistic.com
ARG SENTRY_DSN=https://98a0571e1550242f4574ec83627361b8@sentry.cp.2a-logistic.com/2
ARG SENTRY_URL=https://sentry.cp.2a-logistic.com
ARG SENTRY_PROJECT=2a-user
ARG SENTRY_ORG=sentry
ARG SENTRY_ENVIRONMENT=production
ARG SENTRY_RELEASE=
ARG SENTRY_VERIFY_BUTTON=false
ARG FLUTTER_TAG=3.50.2
ARG FLUTTER_REVISION=7ba05ddf9b7af365a5d690bd7c42718d74a17a75

USER root
WORKDIR /workspace
COPY --from=getsentry/sentry-cli:2.52.0 /bin/sentry-cli /usr/local/bin/sentry-cli

ENV PATH="/sdks/flutter/bin:${PATH}"
ENV FLUTTER_SUPPRESS_ANALYTICS=true

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils zip \
    && apt-get clean

# Cirrus no longer publishes Flutter SDK images. Fetch the exact stable revision.
RUN git init --initial-branch=stable /sdks/flutter \
    && git -C /sdks/flutter remote add origin https://github.com/flutter/flutter.git \
    && git -C /sdks/flutter fetch --depth=1 origin refs/tags/${FLUTTER_TAG}:refs/tags/${FLUTTER_TAG} \
    && git -C /sdks/flutter checkout -B stable ${FLUTTER_TAG} \
    && test "$(git -C /sdks/flutter rev-parse HEAD)" = "${FLUTTER_REVISION}" \
    && flutter precache --web

WORKDIR /workspace/2a-user
COPY . .
RUN cp -a .coolify/2a-shared /workspace/2a-shared

RUN flutter pub get
RUN --mount=type=secret,id=SENTRY_AUTH_TOKEN \
    FULL_VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: //') && \
    BUILD_NUMBER=$(echo "$FULL_VERSION" | cut -d'+' -f2) && \
    SOURCE_HASH=$( \
      { \
        find lib web assets .coolify/2a-shared -type f -print0 | \
          LC_ALL=C sort -z | xargs -0 sha256sum; \
        sha256sum pubspec.yaml pubspec.lock tools/embed_sentry_web_sources.dart tools/prepare_web_engine.dart; \
        printf '%s\n' \
          "flutter=$FLUTTER_REVISION" \
          "api=$API_BASE_URL" \
          "media=$MEDIA_BASE_URL" \
          "dsn=$SENTRY_DSN" \
          "environment=$SENTRY_ENVIRONMENT" \
          "verify=$SENTRY_VERIFY_BUTTON"; \
      } | sha256sum | cut -c1-12 \
    ) && \
    RESOLVED_SENTRY_RELEASE="${SENTRY_RELEASE:-com.twoalogistic.user@$FULL_VERSION}" && \
    RESOLVED_SENTRY_DIST="$BUILD_NUMBER-$SOURCE_HASH" && \
    echo "Sentry artifact identity: $RESOLVED_SENTRY_RELEASE / $RESOLVED_SENTRY_DIST" && \
    flutter build web --release --pwa-strategy none --no-web-resources-cdn \
      --source-maps \
      --dart-define=API_BASE_URL="$API_BASE_URL" \
      --dart-define=MEDIA_BASE_URL="$MEDIA_BASE_URL" \
      --dart-define=SENTRY_DSN="$SENTRY_DSN" \
      --dart-define=SENTRY_ENVIRONMENT="$SENTRY_ENVIRONMENT" \
      --dart-define=SENTRY_RELEASE="$RESOLVED_SENTRY_RELEASE" \
      --dart-define=SENTRY_DIST="$RESOLVED_SENTRY_DIST" \
      --dart-define=SENTRY_VERIFY_BUTTON="$SENTRY_VERIFY_BUTTON" && \
    dart tools/prepare_web_engine.dart build/web && \
    if [ ! -s /run/secrets/SENTRY_AUTH_TOKEN ]; then \
      echo "ERROR: SENTRY_AUTH_TOKEN build secret is required for a production web build." >&2; \
      exit 1; \
    fi && \
    mkdir -p build/sentry-web && \
    cp build/web/main.dart.js build/web/main.dart.js.map build/sentry-web/ && \
    dart tools/embed_sentry_web_sources.dart build/sentry-web/main.dart.js.map && \
    sentry-cli sourcemaps inject build/sentry-web && \
    dart tools/embed_sentry_web_sources.dart --verify build/sentry-web/main.dart.js.map && \
    export SENTRY_AUTH_TOKEN="$(cat /run/secrets/SENTRY_AUTH_TOKEN)" && \
    SENTRY_URL="$SENTRY_URL" sentry-cli releases new \
      --org "$SENTRY_ORG" --project "$SENTRY_PROJECT" "$RESOLVED_SENTRY_RELEASE" && \
    SENTRY_URL="$SENTRY_URL" sentry-cli sourcemaps upload \
      --org "$SENTRY_ORG" --project "$SENTRY_PROJECT" \
      --release "$RESOLVED_SENTRY_RELEASE" --dist "$RESOLVED_SENTRY_DIST" \
      --wait build/sentry-web && \
    cp build/sentry-web/main.dart.js build/web/main.dart.js && \
    sed -i '/^[[:space:]]*\/\/# sourceMappingURL=.*$/d' build/web/main.dart.js && \
    find build/web -type f -name '*.map' -delete

FROM nginx:1.27-alpine

COPY deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /workspace/2a-user/build/web /usr/share/nginx/html

EXPOSE 80
