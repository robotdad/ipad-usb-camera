# Working on iPad USB Camera

## Purpose and current truth

This project lets someone put Mac Teams on an iPad through Sidecar and use that iPad's front camera in the meeting. Teams stays on the Mac; the iPad need not run a work app or sign into a managed work account.

The supported source-build path is iPad capture + visible PiP → USB/iproxy → Mac receiver + local HTTP relay → OBS Virtual Camera → Teams. The native CMIO camera extension compiles but its installation/activation still needs eligible paid Apple signing and real verification. There is no App Store release. Read README.md, docs/guide/setup.md, docs/guide/architecture.md, and VALIDATION.md before changing claims.

## First actions in a new checkout

- Inspect `git status` and preserve user changes, especially local Xcode signing-team selections. Do not reset or overwrite them as cleanup.
- Read these instructions and the relevant guide before running device/UI work.
- Discover the actual Mac, developer tools, attached iPad, identifiers, and app versions. Never copy the original author's local paths, UDID, team ID, accounts, or serials into a new setup.
- Prefer full Xcode via `DEVELOPER_DIR` for Apple builds. Do not change the systemwide developer directory if a per-command setting suffices.
- Follow the setup guide and prepare reversible configuration/builds before asking the owner to handle required permissions.

## Entry points

- `Package.swift`: Mac preview, ReceiverCore, FrameRelay, CameraFrames, CameraChecks.
- `project.yml`: iPad app project definition; regenerate with `xcodegen generate --spec project.yml`.
- `native-camera.yml`: native Mac project definition; regenerate only that project when relevant.
- `scripts/start-obs-camera.sh`: current meeting startup; setup-obs.py creates a dedicated collection/profile without overwriting saved settings.
- `docs/`: static GitHub Pages site and Markdown guides. Publication source is `main:/docs`.
- `ROADMAP.md`: reliability, native-camera, TestFlight, and App Store gates.

Generated Xcode projects are checked in. Keep them aligned with their YAML definitions, preserve local signing state, and never commit credentials, private keys, certificates, provisioning profiles, build products, device images, or recordings.

## Non-negotiable behavior

- The iPad accepts one direct USB receiver. Do not make the Mac preview, live checker, and native extension compete. OBS reads the Mac HTTP relay, not the iPad directly.
- Keep iPad and Mac transport listeners on loopback; keep `iproxy -l`. LAN exposure, remote transport, authentication, or a protocol change require a deliberate design.
- Preserve the `IPJC` + big-endian UInt32 length + JPEG protocol, its 4 MiB cap, arbitrary TCP chunk handling, and bounded in-flight work.
- Preserve generation-based cancellation, explicit-disconnect semantics, and reconnect behavior. Do not allow stale callbacks to mutate a new connection.
- Output black when source video becomes stale; do not leave old camera images visible indefinitely.
- The current target is 1280×720 source at 30 fps. Measure incoming source frames; an OBS/relay output clock can repeat frames and is not an input-fps test.
- Use supported AVKit/AVFoundation PiP/multitasking. The tile must remain visible. Do not introduce silent-audio loops, fake VoIP modes, or security-check bypasses to keep an invisible camera alive.
- Status-only floating PiP was verified locally over Sidecar with fresh USB source frames near 30 fps. In Status mode, keep the floating preview layer detached; do not hide a rendering video layer behind the status view. Preserve the visible tile and treat Store acceptance as unverified.
- Preview connections may not exist during view creation. Preserve the late orientation update and landscape PiP behavior.
- Video only today. Do not silently add microphone capture, recording, analytics, cloud uploads, or work-account sign-in.
- Preserve users' OBS collections, profiles, recordings, and ongoing meetings. Keep this setup in the dedicated iPad USB Camera collection/profile. The saved virtual-camera route is Source → iPad USB Video.

## Permissions and computer use

Prepare the work first, then clearly identify any step that the owner must perform: Apple Account sign-in/agreements, passwords/keychain approvals, physical-iPad trust/Developer Mode restart, camera access, and system-extension approvals. Never request passwords in chat or enter them through a shell.

Locate the UI on the actual macOS version. The reference system grouped OBS under Extensions by app, with a switch called “Provides additional functionality for media applications”; a generic Camera Extensions path was insufficient. Distinguish a Mac dialog displayed through Sidecar from an iPad-native prompt. If a Mac security dialog is stranded, temporarily disconnect Sidecar through the Mac's Screen Mirroring UI.

Do not interfere with the user's pointer or active chat/meeting work. Coordinate before UI troubleshooting, and verify the latest UI state rather than acting on stale controls. Do not join calls, send messages, record, or publish camera images just to test a device preview.

## Verification matched to the change

Run `./scripts/test.sh` for receiver/protocol/pixel/relay changes. Use `swift build -c release --product iPadCameraReceiver` for Mac app changes. Compile the iPad app against the appropriate SDK for capture/PiP changes. Run `./scripts/build-native-camera.sh --unsigned` for native extension changes; do not mistake it for install validation.

Hardware gates:

1. Confirm actual physical iPad frames, dimensions, and measured input fps.
2. Verify live Mac preview and relay freshness.
3. Verify OBS source video and a running virtual camera.
4. Verify settled, moving video in Teams. A selected label or briefly cached prior-camera image is insufficient.
5. For background changes, verify PiP with Sidecar foregrounded, orientation, and interruption/resume.

If OBS works but Teams stays black, check Source → iPad USB Video, then fully quit/reopen Teams while OBS remains running. In the reference setup, switching cameras alone did not fix it. Do not claim a single root cause without evidence.

`CameraChecks --live` needs the iPad's direct connection. Use `/health` to measure source counts without stealing the active receiver. Optional FFmpeg/AVFoundation checks must discover supported camera modes first and use a null output/statistics; the OBS device's nominal format can differ from the source. Do not save footage by default.

After relevant checks pass, avoid repeated/broader testing unless a new change or failure justifies it. Record observed versions/results and remaining limits in VALIDATION.md, without personal/device identifiers or user imagery.

## Website, docs, branding, and releases

- Run `python3 scripts/check-site.py` for local site/document link and SVG checks; visually inspect desktop and narrow layouts when changing the site.
- Keep all site assets local, relative paths compatible with `/ipad-usb-camera/`, accessible focus/contrast, functional copy controls, and reduced-motion behavior.
- SVGs are vector masters. The owner selected Loopback in graphite. Both apps use exports from those vector masters; regenerate with `scripts/generate-app-icons.sh`. Additional platform appearances remain a release gate.
- Keep setup instructions complete for a new Mac and clear about free signing's seven-day expiry and the OBS dependency.
- Never imply native activation, broad device compatibility, notarized packaging, TestFlight, or App Store availability is already verified.
- The current usbmuxd socket connection was denied in isolated App Sandbox probes, even with USB/network entitlements. Read `docs/guide/mac-app-store-assessment.md`; repeat with `scripts/check-usb-sandbox.sh` when revisiting distribution. Prefer the signed/notarized direct Mac route until a supported sandbox-compatible transport is established.
- Paid Apple membership is necessary for the native signing route but is not sufficient proof of Store compatibility. Resolve helper/USB sandboxing, entitlements, privacy, distribution, and review gates in ROADMAP.md.
- Preserve MIT licensing and third-party notices. Do not bundle third-party binaries without reviewing their licenses and signing/distribution needs.

Finish with the concrete outcome, checks performed, material limits, and what was left running. Reference public setup/roadmap pages rather than dumping private machine details into a handback.
