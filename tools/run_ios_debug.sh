#!/bin/bash
# USB only. Xcode launches the app; Flutter discovers it by bundle and port,
# even when the iPhone's Bonjour hostname differs from its display name.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $# != 1 || ! $1 =~ ^([0-9a-fA-F]{8}-[0-9a-fA-F]{16}|[0-9a-fA-F]{40})$ ]]; then
    echo 'Подключите iPhone по USB и подставьте UDID из flutter devices в tools/run_ios_debug.sh <UDID>' >&2
    exit 2
fi
udid=$1
xcode=$(xcode-select -p)
xcode=${xcode%/Contents/Developer}
workspace="$PWD/ios/Runner.xcworkspace"
# A fresh port distinguishes this session from an older process or another phone.
port=$((49152 + RANDOM % 16384))

echo 'Подготавливаю Runner для запуска из Xcode…'
flutter build ios --debug --config-only --no-pub -d "$udid"
sdk=$(sed -n 's/^FLUTTER_ROOT=//p' ios/Flutter/Generated.xcconfig)
# Match the constructor signatures compiled by Xcode. Flutter attach defaults
# to tracking, but build ios --config-only can generate a non-tracking build.
tracking=--track-widget-creation
if grep -qi '^TRACK_WIDGET_CREATION=false$' ios/Flutter/Generated.xcconfig; then
    tracking=--no-track-widget-creation
fi
automation="$sdk/packages/flutter_tools/bin/xcode_debug.js"
if [[ ! -f $automation || $xcode != *.app ]]; then
    echo 'Проверьте выбранный Xcode и наличие xcode_debug.js в Flutter SDK.' >&2
    exit 1
fi

open -g -a "$xcode" "$workspace"
if ! xcrun osascript -l JavaScript "$automation" debug \
    --xcode-path "$xcode" --project-path "$PWD/ios/Runner.xcodeproj" \
    --workspace-path "$workspace" --project-name Runner --scheme Runner \
    --device-id "$udid" --skip-building=false \
    --launch-args "[\"--vm-service-port=$port\"]" | python3 -c '
import json, sys
reply = sys.stdin.read()
try:
    result = json.loads(reply[reply.index("{"):])
except ValueError:
    sys.exit(1)
sys.exit(not (result.get("status") and (result.get("debugResult") or {}).get("status") == "running"))'
then
    echo 'Xcode не начал отладку. Проверьте подключение, разблокировку iPhone и разрешение управления Xcode.' >&2
    exit 1
fi

echo 'Ожидаю запуск приложения. Ход сборки и ошибки видны в Xcode.'
# Keep the ordinary interactive Flutter terminal and diagnostics.
exec flutter attach -d "$udid" --device-connection=attached "$tracking" \
    --app-id com.twoalogistic.user --device-vmservice-port="$port"
