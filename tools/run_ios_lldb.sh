#!/bin/bash
# Usage: tools/run_ios_lldb.sh [iPhone UDID] [flutter run options]
# Keep the workaround local to this command. A normal flutter run stays unchanged.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ${1:-} =~ ^([0-9a-fA-F]{8}-[0-9a-fA-F]{16}|[0-9a-fA-F]{40})$ ]]; then
    device=$1
    shift
    set -- -d "$device" "$@"
fi

export PATH="$PWD/tools/ios_lldb:$PATH"
exec flutter run --debug --device-connection=attached "$@"
