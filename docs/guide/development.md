# Development and maintenance

Read [AGENTS.md](../../AGENTS.md) before changing the project. [Architecture](architecture.md) explains the transport, ownership, privacy, and timing rules.

## Projects

| Entry point | Purpose |
| --- | --- |
| `Package.swift` | Mac preview, receiver, OBS relay, pixel helpers, and standalone checks |
| `project.yml` → `iPadUSBCamera.xcodeproj` | iPad app |
| `native-camera.yml` → `iPadNativeCamera.xcodeproj` | Future native camera setup app and system extension |
| `docs/` | Buildless GitHub Pages site plus Markdown guides |

Generated Xcode projects are committed for convenience. Edit the appropriate YAML definition and regenerate only its project. Preserve local signing choices and never commit certificates, provisioning profiles, or credentials. A local Personal Team selection can remain an unstaged project change.

## Build and check

```sh
./scripts/test.sh
swift build -c release --product iPadCameraReceiver
./scripts/build-native-camera.sh --unsigned
```

For an unsigned iPad compile without installing:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project iPadUSBCamera.xcodeproj -scheme iPadCamera \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

Select an appropriate `DEVELOPER_DIR` for nonstandard Xcode paths. The repository's helpers prefer full Xcode at its standard location when that environment variable is unset.

The default checks exercise TCP fragmentation/coalescing/bad lengths, JPEG decoding through a real loopback connection, disconnect/reconnect, virtual-camera pixel buffers/timing, and OBS relay streaming/stale-image replacement. They do not establish physical iPad, PiP, Sidecar, or Teams compatibility.

## Hardware verification

Follow the setup guide and record results in `VALIDATION.md`. Capture changes need foreground and PiP/Sidecar checks; transport changes need reconnect checks; OBS changes need actual virtual-camera output and settled Teams video.

`swift run CameraChecks --live` uses the iPad's direct connection. Disconnect the Mac preview first, run it, then reconnect the preview. Do not leave the native extension competing for that connection.

For the OBS route, `/health` provides incoming frame count/freshness and streaming-client count. Measure the source over several seconds. A relay/OBS 30 fps clock can hide repeated source frames.

An optional FFmpeg/AVFoundation diagnostic can verify the signed virtual camera independently, using a null output and frame statistics. Discover device names and supported modes on the current Mac first. The reference OBS endpoint advertised 1920×1080 at 60 fps but actually delivered the 30 fps source. Do not save camera footage or assume a requested mode is supported.

## Website and vector assets

The site is static HTML/CSS/JS, published by GitHub Pages from `main:/docs`. There is no backend, package install, analytics, or remote font dependency.

```sh
python3 scripts/check-site.py
python3 -m http.server 8765 --directory docs
```

Check desktop and narrow layouts, keyboard focus, navigation, copy buttons, icon downloads, and reduced-motion behavior. Source SVGs in `docs/assets/icons/` are editable vector artwork. The approved Loopback graphite icons are used by both apps. Run `./scripts/generate-app-icons.sh` after editing the vector masters (requires `rsvg-convert`, available through Homebrew’s `librsvg`). Generated iPad asset catalogs and the Mac ICNS are checked in, so normal builds do not require the exporter.

Keep claims aligned across the website, README, roadmap, and validation log. Never present the native extension as installed, the App Store release as available, or a device/OS combination as tested without evidence.

## Releases

The current checkout is a source-build prototype. `ROADMAP.md` defines release gates. Reconcile Info.plist version strings and build settings before versioned releases; generated metadata must not silently override the intended version. Validate signing and installation on a clean machine before packaging.

MIT covers this project's code and original vector artwork. External dependencies retain their own licenses. A distributable bundle needs an inventory and notices for any included USB/OBS or other components; a Homebrew dependency is not automatically a redistributable app component.

## USB sandbox diagnostic

Run `./scripts/check-usb-sandbox.sh` for the isolated socket probe and read the [Mac App Store assessment](mac-app-store-assessment.md). It does not compete for the camera stream. The loopback control requires a running Mac companion; a refused connection when the companion is closed is not a sandbox denial. Results live under `.build/sandbox-audit/` and contain no device identifiers or imagery.
