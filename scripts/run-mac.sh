#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" ]] && [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
swift build -c release
bin_path="$(swift build -c release --show-bin-path)"
app="$PWD/.build/iPad USB Camera.app"
mkdir -p "$app/Contents/MacOS"
cp "$bin_path/iPadCameraReceiver" "$app/Contents/MacOS/iPadCameraReceiver"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>iPadCameraReceiver</string>
<key>CFBundleIdentifier</key><string>com.robotdad.ipad-usb-camera.receiver</string>
<key>CFBundleName</key><string>iPad USB Camera</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
open "$app"
