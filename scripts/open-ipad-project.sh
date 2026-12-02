#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" ]] && [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! /usr/bin/xcodebuild -version >/dev/null 2>&1; then
  echo 'Install full Xcode and open it once, then select it:' >&2
  echo '  sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer' >&2
  exit 1
fi
open iPadUSBCamera.xcodeproj
