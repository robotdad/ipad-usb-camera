# iPad USB Camera

A personal iPad camera → USB → Mac preview prototype. No Teams installation on the iPad, App Store submission, cloud service, or Wi-Fi transport is needed. This first phase does **not** yet publish a virtual webcam to Teams.

## Current design

- Native iPad app: front camera, 1280×720 capture, JPEG frames at up to 15 fps.
- iPad listens on loopback port 28765; it does not advertise or listen on Wi-Fi.
- `iproxy` forwards Mac loopback port 28765 to that iPad port through USB using usbmuxd.
- Native SwiftUI Mac app displays video, connection status, frame count, and received fps.
- The sender allows one frame in flight and discards frames when busy, avoiding an unbounded video backlog.
- App stops capture when backgrounded. While streaming, it keeps the iPad awake.

JPEG keeps this proof of concept easy to inspect and debug. H.264, dynamic orientation, microphone transport, and a macOS virtual camera are follow-up work.

## Requirements

- iPad with iPadOS 16 or later and a data-capable USB cable.
- Full Xcode with the iOS SDK and device support matching the iPad's OS. Command Line Tools alone cannot build/install the iPad app.
- A free Apple Account added in Xcode. Free Personal Team installations expire after seven days; rebuild and install again when needed.
- Developer Mode enabled on the iPad (Settings → Privacy & Security; pair with Xcode first if it isn't shown).
- macOS 13+ for the receiver; Swift 5.9+ for building it.
- Homebrew `libusbmuxd` (`iproxy`); `xcodegen` is only needed if regenerating the checked-in Xcode project.

```sh
brew install libusbmuxd xcodegen
```

## 1. Install the iPad app directly

1. Install Xcode, open it, complete its first-run setup, and install iOS platform support if prompted.
2. If the active developer tools still point to Command Line Tools, select Xcode in Xcode → Settings → Locations → Command Line Tools.
3. Connect/unlock the iPad and approve Trust This Computer if prompted.
4. Open `iPadUSBCamera.xcodeproj`.
5. In Xcode → Settings → Apple Accounts, sign in with your Apple Account.
6. Select the **iPadCamera** target → Signing & Capabilities. Leave automatic signing enabled and choose your **Personal Team**. No paid membership is needed for this target.
7. Select your physical iPad as the run destination. Enable Developer Mode when prompted; this requires an iPad restart and confirmation on the iPad.
8. Run the app. If iPadOS asks you to trust the developer, follow the prompt in Settings → General → VPN & Device Management.
9. Accept the camera permission and tap **Start camera**. Keep the app visible and the iPad unlocked.

The default bundle identifier is `com.robotdad.ipad-usb-camera`. If Xcode reports it is unavailable, change it to a unique identifier under your account in Signing & Capabilities. Credentials and signing team IDs are not stored in this repository.

Hold the iPad in landscape with its top edge on the left (landscape-right orientation). The front-camera image is mirrored for a self-view. Dynamic orientation is not implemented yet.

## 2. Start the USB bridge

In a terminal:

```sh
cd ~/Source/ipad-usb-camera
./scripts/usb-bridge.sh
```

Leave it running. It explicitly uses USB devices only (`-l`) and binds the Mac listener to `127.0.0.1`.

If multiple iOS devices are attached, pass the desired device UDID:

```sh
./scripts/usb-bridge.sh YOUR_DEVICE_UDID
```

## 3. Open the Mac preview

In a second terminal:

```sh
cd ~/Source/ipad-usb-camera
./scripts/run-mac.sh
```

Click **Connect / Reconnect**. The first real-device success criterion is live front-camera video with an increasing frame counter and a nonzero fps value. Disconnecting the USB cable should stop the stream; reconnect the cable and click **Connect / Reconnect** to resume.

The Mac app connects automatically when its window opens; use **Connect / Reconnect** after restarting the iPad app or USB bridge.

To check actual iPad frames without opening the preview, leave the preview disconnected and run:

```sh
swift run CameraChecks --live
```

This waits up to 45 seconds for the camera, then checks at least 60 decoded frames and reports the received resolution and frame rate. It does not save camera images. The iPad accepts one receiver at a time, so disconnect the preview before this check.

The Mac app uses a local ad-hoc signature and does not require your Apple Account or a paid developer membership.

## Troubleshooting

- **Connection unavailable / connection refused:** ensure the bridge is running and the iPad app has Start camera enabled. Check that the iPad is unlocked and trusted. Port 28765 must be free on the Mac.
- **No device found:** use a data-capable cable, unlock the iPad, and check Finder/Xcode sees it. If several devices are connected, specify the UDID.
- **Black/no new video:** keep the iPad app in the foreground and check camera permission. Stop/start the camera, then reconnect on the Mac.
- **App expired:** select the Personal Team in Xcode and run it on the iPad again.
- **Unsupported device OS:** update Xcode and its iOS device support. A simulator cannot verify the camera or USB path.
- **Cannot bind port:** stop another copy of the USB bridge or receiver test using port 28765.

## Development

```sh
./scripts/test.sh
swift build -c release
xcodegen generate  # after editing project.yml
```

The wire protocol is `IPJC` (four bytes), a big-endian UInt32 JPEG byte length, then JPEG data. Frames must be 1 byte to 4 MiB. TCP framing tests cover arbitrary splits, combined packets, and malformed headers/lengths. Mac receiver integration tests use synthetic images over loopback; they do not substitute for iPad hardware testing.

## Project layout

- `iPadCamera/`: capture, JPEG encoding, and loopback stream server.
- `MacReceiver/`: preview UI.
- `ReceiverCore/`: local TCP receiver and JPEG decoding.
- `Checks/`: framing and real loopback receiver checks, without XCTest.
- `Shared/`: framing shared by both apps.
- `project.yml`: reproducible iPad Xcode project definition.
- `scripts/`: USB bridge and Mac app launcher.

## Verification status

See `VALIDATION.md` for what has actually been checked. iPad capture, free-account signing, and the USB tunnel require installation on the physical iPad before they can be claimed working.

## Native camera for Teams

The native macOS camera extension is implemented in `NativeCamera/`. It compiles and its pixel/frame checks pass, but Xcode rejects installing it with a free Personal Team because that account does not support the System Extension capability. See [native camera setup](NativeCamera/README.md) for the exact status and signing requirements. The USB preview remains usable independently.
