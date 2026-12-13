#!/bin/bash
# Build script for Flutter Web + Android AAB/APK
# Web deploy goes through GitHub + Coolify. APK files are uploaded to the
# production backend releases volume on the new Coolify server.

set -e  # Exit on error

# ── Configuration ──
PRODUCTION_SSH="root@5.188.158.33"
RELEASES_DIR="/var/lib/docker/volumes/zc9s2du0h9jtyxlnaq552rkd-releases/_data"
DOWNLOAD_BASE="${DOWNLOAD_BASE:-https://prod-api.cp.2a-logistic.com/api/releases}"

COOLIFY_API="${COOLIFY_API:-https://cp.2a-logistic.com/api/v1}"
COOLIFY_APP_UUID="t4zsq97vzl8h46lkidi0f29w"
COOLIFY_WEB_BRANCH="main"
WEB_URL="https://cabinet.2a-logistic.ru"
WEB_API_BASE_URL="${WEB_API_BASE_URL:-https://prod-api.cp.2a-logistic.com/api}"
WEB_MEDIA_BASE_URL="${WEB_MEDIA_BASE_URL:-https://prod-api.cp.2a-logistic.com}"
MOBILE_API_BASE_URL="${MOBILE_API_BASE_URL:-$WEB_API_BASE_URL}"
MOBILE_MEDIA_BASE_URL="${MOBILE_MEDIA_BASE_URL:-$WEB_MEDIA_BASE_URL}"
SENTRY_URL="${SENTRY_URL:-https://sentry.cp.2a-logistic.com}"
SENTRY_DSN="${SENTRY_DSN:-https://98a0571e1550242f4574ec83627361b8@sentry.cp.2a-logistic.com/2}"
SENTRY_PROJECT="${SENTRY_PROJECT:-2a-user}"
SENTRY_ORG="${SENTRY_ORG:-sentry}"

SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new)

ensure_android_java_home() {
  local android_studio_jbr="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  if [ -d "$android_studio_jbr" ]; then
    export JAVA_HOME="$android_studio_jbr"
    echo "☕ Using Android Studio JBR: $JAVA_HOME"
  fi
}

load_coolify_token() {
  if [ -n "${COOLIFY_TOKEN:-}" ]; then
    return 0
  fi

  if command -v security >/dev/null 2>&1; then
    local keychain_account
    for keychain_account in "${COOLIFY_KEYCHAIN_ACCOUNT:-}" "${USER:-}" "${SUDO_USER:-}" "$(stat -f %Su "$PWD" 2>/dev/null || true)"; do
      if [ -z "$keychain_account" ]; then
        continue
      fi

      local keychain_token
      keychain_token=$(security find-generic-password -a "$keychain_account" -s 2a-logistic-coolify-token -w 2>/dev/null || true)
      if [ -n "$keychain_token" ]; then
        export COOLIFY_TOKEN="$keychain_token"
        return 0
      fi
    done
  fi

  if command -v launchctl >/dev/null 2>&1; then
    local launchctl_token
    launchctl_token=$(launchctl getenv COOLIFY_TOKEN 2>/dev/null || true)
    if [ -n "$launchctl_token" ]; then
      export COOLIFY_TOKEN="$launchctl_token"
    fi
  fi
}

load_sentry_auth_token() {
  if [ -n "${SENTRY_AUTH_TOKEN:-}" ]; then
    return 0
  fi

  if command -v security >/dev/null 2>&1; then
    local keychain_account
    for keychain_account in "${SENTRY_KEYCHAIN_ACCOUNT:-}" "${USER:-}" "${SUDO_USER:-}" "$(stat -f %Su "$PWD" 2>/dev/null || true)"; do
      if [ -z "$keychain_account" ]; then
        continue
      fi

      local keychain_token
      keychain_token=$(security find-generic-password -a "$keychain_account" -s 2a-user-sentry-auth-token -w 2>/dev/null || true)
      if [ -n "$keychain_token" ]; then
        export SENTRY_AUTH_TOKEN="$keychain_token"
        return 0
      fi
    done
  fi

  if command -v launchctl >/dev/null 2>&1; then
    local launchctl_token
    launchctl_token=$(launchctl getenv SENTRY_AUTH_TOKEN 2>/dev/null || true)
    if [ -n "$launchctl_token" ]; then
      export SENTRY_AUTH_TOKEN="$launchctl_token"
    fi
  fi
}

# ── Extract version from pubspec.yaml ──
FULL_VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: //')
VERSION=$(echo "$FULL_VERSION" | cut -d'+' -f1)
BUILD_NUMBER=$(echo "$FULL_VERSION" | cut -d'+' -f2)
echo "📦 Version: $VERSION (build $BUILD_NUMBER)"

SENTRY_RELEASE="${SENTRY_RELEASE:-com.twoalogistic.user@$FULL_VERSION}"
SENTRY_DIST="${SENTRY_DIST:-$BUILD_NUMBER}"
load_sentry_auth_token
SENTRY_DART_DEFINES=()
if [ -n "${SENTRY_DSN:-}" ]; then
  SENTRY_ENVIRONMENT="${SENTRY_ENVIRONMENT:-production}"
  SENTRY_DART_DEFINES+=(--dart-define=SENTRY_DSN="$SENTRY_DSN")
  SENTRY_DART_DEFINES+=(--dart-define=SENTRY_ENVIRONMENT="$SENTRY_ENVIRONMENT")
  SENTRY_DART_DEFINES+=(--dart-define=SENTRY_RELEASE="$SENTRY_RELEASE")
  SENTRY_DART_DEFINES+=(--dart-define=SENTRY_DIST="$SENTRY_DIST")
  if [ -n "${SENTRY_SAMPLE_RATE:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_SAMPLE_RATE="$SENTRY_SAMPLE_RATE")
  fi
  if [ -n "${SENTRY_ENABLE_TRACES:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_ENABLE_TRACES="$SENTRY_ENABLE_TRACES")
  fi
  if [ -n "${SENTRY_TRACES_SAMPLE_RATE:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_TRACES_SAMPLE_RATE="$SENTRY_TRACES_SAMPLE_RATE")
  fi
  if [ -n "${SENTRY_VERIFY_BUTTON:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_VERIFY_BUTTON="$SENTRY_VERIFY_BUTTON")
  fi
  if [ -n "${SENTRY_REPLAY_SESSION_SAMPLE_RATE:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_REPLAY_SESSION_SAMPLE_RATE="$SENTRY_REPLAY_SESSION_SAMPLE_RATE")
  fi
  if [ -n "${SENTRY_REPLAY_ON_ERROR_SAMPLE_RATE:-}" ]; then
    SENTRY_DART_DEFINES+=(--dart-define=SENTRY_REPLAY_ON_ERROR_SAMPLE_RATE="$SENTRY_REPLAY_ON_ERROR_SAMPLE_RATE")
  fi
  echo "🧭 Sentry: enabled ($SENTRY_ENVIRONMENT, release $SENTRY_RELEASE, dist $SENTRY_DIST)"
else
  echo "🧭 Sentry: disabled (SENTRY_DSN is empty)"
fi

sync_coolify_shared() {
  local src="../2a-shared"
  local dst=".coolify/2a-shared"

  if [ ! -d "$src" ]; then
    echo "❌ Shared package not found at $src"
    exit 1
  fi

  echo "🔁 Syncing 2a-shared for Coolify Docker build..."
  mkdir -p .coolify
  if command -v rsync >/dev/null 2>&1; then
    rsync -a --delete \
      --exclude '.git' \
      --exclude '.gitignore' \
      --exclude '.dart_tool' \
      --exclude '.gitnexus' \
      --exclude '.code-review-graph' \
      --exclude '.code-review-graphignore' \
      --exclude '.codegraph' \
      --exclude '.claude' \
      --exclude 'AGENTS.md' \
      --exclude 'CLAUDE.md' \
      --exclude 'CHANGELOG.md' \
      --exclude 'README.md' \
      --exclude 'test' \
      --exclude 'build' \
      --exclude '.DS_Store' \
      "$src/" "$dst/"
  else
    rm -rf "$dst"
    mkdir -p "$dst"
    cp -R "$src/." "$dst/"
    find "$dst" \
      \( -name '.git' -o -name '.gitignore' -o -name '.dart_tool' -o -name '.gitnexus' -o -name '.code-review-graph' \
      -o -name '.code-review-graphignore' -o -name '.codegraph' -o -name '.claude' \
      -o -name 'AGENTS.md' -o -name 'CLAUDE.md' -o -name 'CHANGELOG.md' -o -name 'README.md' \
      -o -name 'test' -o -name 'build' -o -name '.DS_Store' \) -prune -exec rm -rf {} +
  fi
}

run_sentry_upload() {
  local label="$1"
  if [[ "${SENTRY_DSN:-}" == *"hawk.so"* ]]; then
    echo "🧭 Sentry: skip debug upload for ${label} (Hawk DSN is configured)"
    return 0
  fi

  if [[ "${SENTRY_UPLOAD_SKIP:-}" =~ ^(1|true|yes)$ ]]; then
    echo "🧭 Sentry: skip debug upload for ${label} (SENTRY_UPLOAD_SKIP=${SENTRY_UPLOAD_SKIP})"
    return 0
  fi

  if [ -z "${SENTRY_AUTH_TOKEN:-}" ]; then
    echo "🧭 Sentry: skip debug upload for ${label} (SENTRY_AUTH_TOKEN is empty)"
    return 0
  fi

  local max_attempts="${SENTRY_UPLOAD_RETRIES:-2}"
  if ! [[ "$max_attempts" =~ ^[0-9]+$ ]] || [ "$max_attempts" -lt 1 ]; then
    max_attempts=1
  fi

  local attempt exit_code=0
  for attempt in $(seq 1 "$max_attempts"); do
    if [ "$max_attempts" -gt 1 ]; then
      echo "🧭 Sentry: uploading debug files/source maps for ${label} (attempt ${attempt}/${max_attempts})..."
    else
      echo "🧭 Sentry: uploading debug files/source maps for ${label}..."
    fi

    local errexit_was_on=0
    case "$-" in
      *e*) errexit_was_on=1 ;;
    esac

    set +e
    SENTRY_URL="$SENTRY_URL" \
    SENTRY_PROJECT="$SENTRY_PROJECT" \
    SENTRY_ORG="$SENTRY_ORG" \
    SENTRY_RELEASE="$SENTRY_RELEASE" \
    SENTRY_DIST="$SENTRY_DIST" \
      dart run sentry_dart_plugin \
        --sentry-define=url="$SENTRY_URL" \
        --sentry-define=project="$SENTRY_PROJECT" \
        --sentry-define=org="$SENTRY_ORG" \
        --sentry-define=release="$SENTRY_RELEASE" \
        --sentry-define=dist="$SENTRY_DIST" \
        --sentry-define=commits=false
    exit_code=$?

    if [ "$errexit_was_on" -eq 1 ]; then
      set -e
    else
      set +e
    fi

    if [ "$exit_code" -eq 0 ]; then
      return 0
    fi

    echo "⚠️  Sentry debug upload failed for ${label} (exit ${exit_code})."
    if [ "$attempt" -lt "$max_attempts" ]; then
      echo "   Retrying in 10 seconds..."
      sleep 10
    fi
  done

  if [[ "${SENTRY_UPLOAD_STRICT:-}" =~ ^(1|true|yes)$ ]]; then
    echo "❌ Sentry debug upload failed and SENTRY_UPLOAD_STRICT=${SENTRY_UPLOAD_STRICT}; aborting."
    return "$exit_code"
  fi

  echo "⚠️  Continuing without Sentry debug upload for ${label}."
  echo "   Set SENTRY_UPLOAD_STRICT=1 to make this step mandatory, or SENTRY_UPLOAD_SKIP=1 to skip it explicitly."
  return 0
}

commit_if_needed() {
  local status
  status=$(git status --short)
  if [ -z "$status" ]; then
    return 0
  fi

  echo ""
  echo "⚠️  Есть незакоммиченные изменения, которые нужны для web deploy:"
  git status --short
  echo ""
  read -p "Закоммитить все изменения и продолжить deploy? [y/N]: " COMMIT_CONFIRM
  if [[ ! "$COMMIT_CONFIRM" =~ ^[Yy]$ ]]; then
    echo "Остановлено. Закоммить изменения вручную и запусти скрипт снова."
    exit 1
  fi

  read -p "Commit message [Deploy user web ${FULL_VERSION}]: " COMMIT_MESSAGE
  COMMIT_MESSAGE=${COMMIT_MESSAGE:-"Deploy user web ${FULL_VERSION}"}
  git add -A
  git commit -m "$COMMIT_MESSAGE"
}

push_coolify_branch() {
  echo "📤 Pushing current HEAD to origin/${COOLIFY_WEB_BRANCH}..."
  git fetch origin "$COOLIFY_WEB_BRANCH" >/dev/null 2>&1 || true

  if git rev-parse --verify "origin/${COOLIFY_WEB_BRANCH}" >/dev/null 2>&1 &&
     ! git merge-base --is-ancestor "origin/${COOLIFY_WEB_BRANCH}" HEAD; then
    echo "⚠️  Текущий HEAD не является fast-forward для origin/${COOLIFY_WEB_BRANCH}."
    echo "   Это нормально для параллельной release-ветки, но требует force-with-lease."
    read -p "Обновить ${COOLIFY_WEB_BRANCH} через --force-with-lease? [y/N]: " FORCE_CONFIRM
    if [[ ! "$FORCE_CONFIRM" =~ ^[Yy]$ ]]; then
      echo "Остановлено. Переключись на ${COOLIFY_WEB_BRANCH}, смержи изменения и запусти скрипт снова."
      exit 1
    fi
    git push --force-with-lease="refs/heads/${COOLIFY_WEB_BRANCH}" origin "HEAD:${COOLIFY_WEB_BRANCH}"
  else
    git push origin "HEAD:${COOLIFY_WEB_BRANCH}"
  fi
}

trigger_coolify_deploy() {
  load_coolify_token

  if [ -z "${COOLIFY_TOKEN:-}" ]; then
    echo "⚠️  COOLIFY_TOKEN не задан. Код запушен; запусти deploy в Coolify вручную:"
    echo "   ${WEB_URL} / app ${COOLIFY_APP_UUID}"
    return 0
  fi

  echo "🚀 Triggering Coolify deploy..."
  curl -fsS \
    -X POST \
    -H "Authorization: Bearer ${COOLIFY_TOKEN}" \
    "${COOLIFY_API}/deploy?uuid=${COOLIFY_APP_UUID}&force=false"
  echo ""
}

update_manifest_section() {
  local manifest_file="$1"
  local section="$2"
  local latest_version="$3"
  local download_url="$4"
  local size="$5"
  local sha256="$6"
  local changelog="$7"
  local changelog_b64
  changelog_b64=$(printf '%s' "$changelog" | base64 | tr -d '\n')

  ssh "${SSH_OPTS[@]}" "$PRODUCTION_SSH" "python3 - '$RELEASES_DIR/$manifest_file' '$section' '$latest_version' '$download_url' '$size' '$sha256' '$changelog_b64' <<'PYEOF'
import base64
import json
import os
import sys

path, section, latest_version, download_url, size, sha256, changelog_b64 = sys.argv[1:]
try:
    with open(path, 'r') as f:
        data = json.load(f)
except Exception:
    data = {}

section_data = data.get(section)
if not isinstance(section_data, dict):
    section_data = {}

section_data.update({
    'latestVersion': latest_version,
    'downloadUrl': download_url,
    'size': int(size),
    'sha256': sha256,
    'changelog': base64.b64decode(changelog_b64).decode('utf-8'),
})
section_data.setdefault('minVersion', '1.0.0')
data[section] = section_data

if 'ios' not in data:
    data['ios'] = {'minVersion': '1.0.0', 'latestVersion': latest_version, 'storeUrl': ''}

tmp = path + '.tmp'
with open(tmp, 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
os.rename(tmp, path)
print('OK')
PYEOF"
}

# ── Ask what to build ──
echo ""
echo "Что собрать?"
echo "  1) WEB"
echo "  2) RuStore (AAB)"
echo "  3) APK"
echo "  4) APK + WEB"
echo "  5) AAB + WEB"
echo "  6) APK + AAB"
echo "  7) APK + WEB + AAB"
read -p "Выбор [5]: " BUILD_CHOICE
BUILD_CHOICE=${BUILD_CHOICE:-5}

BUILD_WEB=false
BUILD_AAB=false
BUILD_APK=false
case "$BUILD_CHOICE" in
  1) BUILD_WEB=true ;;
  2) BUILD_AAB=true ;;
  3) BUILD_APK=true ;;
  4) BUILD_APK=true; BUILD_WEB=true ;;
  5) BUILD_AAB=true; BUILD_WEB=true ;;
  6) BUILD_APK=true; BUILD_AAB=true ;;
  7) BUILD_APK=true; BUILD_WEB=true; BUILD_AAB=true ;;
  *)
    echo "❌ Неверный выбор: $BUILD_CHOICE"
    exit 1
    ;;
esac

# ── Build Web ──
if $BUILD_WEB; then
  echo ""
  sync_coolify_shared

  echo "🌐 Building Flutter Web..."
  flutter build web --release --pwa-strategy none --no-web-resources-cdn \
    --dart-define=API_BASE_URL="$WEB_API_BASE_URL" \
    --dart-define=MEDIA_BASE_URL="$WEB_MEDIA_BASE_URL" \
    "${SENTRY_DART_DEFINES[@]}"
  echo "🧭 Web source maps are generated and uploaded only inside the Coolify Docker build."
  echo "   This local build is a preflight artifact and is not the production main.dart.js."

  echo "📋 Copying firebase-messaging-sw.js..."
  cp web/firebase-messaging-sw.js build/web/

  commit_if_needed
  push_coolify_branch
  trigger_coolify_deploy
  echo "✅ Web deploy queued: ${WEB_URL}"
fi

# ── Build AAB for RuStore ──
if $BUILD_AAB; then
  echo ""
  echo "🤖 Building Android AAB for RuStore (without REQUEST_INSTALL_PACKAGES)..."
  AAB_PATH="build/app/outputs/bundle/rustoreRelease/app-rustore-release.aab"
  if [[ "${RUSTORE_REUSE_AAB:-}" =~ ^(1|true|yes)$ ]] && [ -f "$AAB_PATH" ]; then
    echo "♻️  Reusing existing AAB: $AAB_PATH"
  else
    ensure_android_java_home
    flutter build appbundle --release --flavor rustore \
      --dart-define=APP_DISTRIBUTION=rustore \
      --dart-define=API_BASE_URL="$MOBILE_API_BASE_URL" \
      --dart-define=MEDIA_BASE_URL="$MOBILE_MEDIA_BASE_URL" \
      "${SENTRY_DART_DEFINES[@]}"
    python3 tools/verify_mobile_release_engine.py "$AAB_PATH"
    run_sentry_upload "rustore-aab"
  fi

  if [ ! -f "$AAB_PATH" ]; then
    echo "❌ AAB not found at $AAB_PATH"
    exit 1
  fi

  AAB_SIZE=$(stat -f%z "$AAB_PATH" 2>/dev/null || stat -c%s "$AAB_PATH" 2>/dev/null)
  echo "  Size: $AAB_SIZE bytes ($(echo "$AAB_SIZE / 1048576" | bc) MB)"

  if [[ -z "${RUSTORE_WHATS_NEW:-}" && -t 0 ]]; then
    echo "📝 Что нового для RuStore (Enter — стандартный текст):"
    read -r RUSTORE_WHATS_NEW
  fi
  RUSTORE_WHATS_NEW=${RUSTORE_WHATS_NEW:-"Исправление ошибок и улучшения стабильности"}

  RUSTORE_RELEASE_DIR="build/rustore-release"
  RUSTORE_RELEASE_REPORT="$RUSTORE_RELEASE_DIR/$FULL_VERSION.json"
  RUSTORE_NOTES="$RUSTORE_RELEASE_DIR/$FULL_VERSION.txt"
  mkdir -p "$RUSTORE_RELEASE_DIR"
  printf '%s\n' "$RUSTORE_WHATS_NEW" >"$RUSTORE_NOTES"
  AAB_SHA256=$(shasum -a 256 "$AAB_PATH" | awk '{print $1}')

  python3 tools/upload_rustore_aab.py \
    --aab "$AAB_PATH" \
    --version-name "$VERSION" \
    --version-code "$BUILD_NUMBER" \
    --expected-sha256 "$AAB_SHA256" \
    --whats-new-file "$RUSTORE_NOTES" \
    --report "$RUSTORE_RELEASE_REPORT" \
    --submit

  echo "✅ RuStore: версия ${VERSION} отправлена на модерацию с автоматической публикацией"
fi

# ── Build APK (direct install) ──
if $BUILD_APK; then
  echo ""
  echo "🤖 Building Android APK for direct install (with REQUEST_INSTALL_PACKAGES)..."
  ensure_android_java_home
  flutter build apk --release --flavor direct \
    --dart-define=APP_DISTRIBUTION=direct \
    --dart-define=API_BASE_URL="$MOBILE_API_BASE_URL" \
    --dart-define=MEDIA_BASE_URL="$MOBILE_MEDIA_BASE_URL" \
    "${SENTRY_DART_DEFINES[@]}"
  APK_PATH="build/app/outputs/flutter-apk/app-direct-release.apk"

  if [ ! -f "$APK_PATH" ]; then
    echo "❌ APK not found at $APK_PATH"
    exit 1
  fi

  python3 tools/verify_mobile_release_engine.py "$APK_PATH"
  run_sentry_upload "direct-apk"

  APK_SHA256=$(shasum -a 256 "$APK_PATH" | awk '{print $1}')
  APK_SIZE=$(stat -f%z "$APK_PATH" 2>/dev/null || stat -c%s "$APK_PATH" 2>/dev/null)
  APK_FILENAME="2a-user-${VERSION}.apk"

  echo "  SHA256: $APK_SHA256"
  echo "  Size:   $APK_SIZE bytes ($(echo "$APK_SIZE / 1048576" | bc) MB)"

  echo ""
  read -p "Changelog (Enter чтобы пропустить): " CHANGELOG
  CHANGELOG=${CHANGELOG:-""}

  echo ""
  echo "📤 Uploading APK to new production server..."
  scp "${SSH_OPTS[@]}" "$APK_PATH" "${PRODUCTION_SSH}:${RELEASES_DIR}/${APK_FILENAME}"
  ssh "${SSH_OPTS[@]}" "$PRODUCTION_SSH" "chmod 644 '${RELEASES_DIR}/${APK_FILENAME}'"

  # Create/update symlink for latest APK (used on site footer)
  echo "🔗 Updating latest APK symlink..."
  ssh "${SSH_OPTS[@]}" "$PRODUCTION_SSH" "cd '${RELEASES_DIR}' && ln -sf '${APK_FILENAME}' 2a-user-latest.apk"

  echo "📝 Updating version.json (android-user section)..."

  update_manifest_section "version-user.json" "android" "$FULL_VERSION" "${DOWNLOAD_BASE}/${APK_FILENAME}" "$APK_SIZE" "$APK_SHA256" "$CHANGELOG"

  echo "✅ APK deployed: ${DOWNLOAD_BASE}/${APK_FILENAME}"
fi
