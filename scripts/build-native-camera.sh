#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" ]] && [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
case "${1:-}" in
  --unsigned)
    signing=(CODE_SIGNING_ALLOWED=NO)
    ;;
  --team)
    if [[ $# -ne 2 || -z "$2" ]]; then
      echo 'Usage: build-native-camera.sh --team APPLE_TEAM_ID' >&2
      exit 2
    fi
    signing=(-allowProvisioningUpdates "DEVELOPMENT_TEAM=$2")
    ;;
  *)
    echo 'Usage: build-native-camera.sh --unsigned | --team APPLE_TEAM_ID' >&2
    echo 'Free Personal Teams cannot sign the System Extension capability.' >&2
    exit 2
    ;;
esac
xcodegen generate --spec native-camera.yml
xcodebuild -quiet -project iPadNativeCamera.xcodeproj -scheme CameraHost \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath DerivedDataNative "${signing[@]}" build
if [[ "$1" == --unsigned ]]; then
  echo 'Unsigned build passed. This build cannot be installed as a camera.'
else
  echo "Signed app: $PWD/DerivedDataNative/Build/Products/Debug/iPad USB Camera Setup.app"
  echo 'Camera activation requires the signed app to be installed in /Applications and approved in System Settings.'
fi
