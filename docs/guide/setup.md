# Set up iPad USB Camera on your own Mac

This guide gets a source build into Teams before a packaged or App Store version exists. It uses a free Apple Account for the iPad app and OBS's signed camera extension for the Mac output.

## What you need

| Component | Requirement |
| --- | --- |
| Mac | macOS 13+ is the code's deployment target; physical verification used macOS 27.2. A compatible Xcode/iPadOS combination is required. |
| iPad | iPadOS 16+ deployment target. PiP camera multitasking requires supported hardware/environment. Verified on the 12.9-inch M1 iPad Pro with iPadOS 18.7.8. |
| Sidecar | A Mac/iPad pair that already works with Sidecar. Meet [Apple's Sidecar requirements](https://support.apple.com/102597), including Apple Account requirements. |
| Xcode | Full Xcode, launched once with first-run setup and iOS device support completed. Command Line Tools alone cannot install the iPad app. |
| Apple Account | A free Personal Team in Xcode is enough for the iPad app. Its provisioning expires after seven days. |
| USB | A data-capable cable. Charging alone does not establish the stream. |
| Tools | [Homebrew](https://brew.sh/), `libusbmuxd` (provides `iproxy`), and XcodeGen. |
| OBS | A current version from [obsproject.com](https://obsproject.com/), installed in `/Applications`. OBS 33.0.3 was used for the working setup. |
| Teams | Teams running on the Mac, already allowed to use the camera. No Teams or work-account setup is needed on the iPad. |

The version numbers above describe the reference setup, not a broad compatibility certification. Start with foreground camera streaming before testing PiP and Sidecar on another iPad.

## Clone and prepare

```sh
git clone https://github.com/robotdad/ipad-usb-camera.git
cd ipad-usb-camera
brew install libusbmuxd xcodegen
./scripts/open-ipad-project.sh
```

The generated `iPadUSBCamera.xcodeproj` is checked in. Run `xcodegen generate --spec project.yml` only if the project definition changed or regeneration is needed. Regeneration can clear your local signing-team selection.

If your tools still point to Command Line Tools, the helper uses `/Applications/Xcode.app` when available. For nonstandard installations, set `DEVELOPER_DIR` to your Xcode's `Contents/Developer` directory or select Xcode in its Settings → Locations → Command Line Tools. No systemwide tool switch is required by the project.

## Install the iPad app

1. Connect and unlock the iPad. Trust the Mac when the iPad asks.
2. In Xcode → Settings → Apple Accounts, sign in with your personal Apple Account. Complete any account agreements or verification yourself.
3. Select the **iPadCamera** target → **Signing & Capabilities**. Keep automatic signing enabled and choose your **Personal Team**.
4. Use a unique bundle identifier if Xcode reports the default is unavailable. Do not commit your signing credentials or profile.
5. Select your physical iPad as the run destination.
6. Enable **Settings → Privacy & Security → Developer Mode** on the iPad if required. Restart and confirm **Turn On** after it boots. Toggling the setting without completing the restart is not enough.
7. Run in Xcode. A codesign keychain prompt on the Mac normally asks for the Mac login/keychain password, not your Apple Account password or iPad passcode. Enter it yourself.
8. If iPadOS blocks the app's first launch, open **Settings → General → VPN & Device Management**, select your account under **Developer App**, and choose **Trust**.
9. Open **iPad USB Camera**, tap **Start camera**, and allow camera access.

No App Store upload is required for this development install. Rebuild/reinstall after free provisioning expires.

If Sidecar places a Mac security dialog on an unreachable display, disconnect Sidecar from the Mac's Control Center → Screen Mirroring. That brings the Mac dialog back to a reachable display. iPad security controls must be handled on the physical iPad.

## Establish USB video first

On the Mac, from the checkout:

```sh
./scripts/start-obs-camera.sh
```

The launcher creates a dedicated OBS collection/profile if absent, starts the USB bridge if needed, builds/opens the Mac preview, and opens OBS. It does not start an internet broadcast or recording.

If more than one iOS device is attached, pass your iPad's UDID:

```sh
./scripts/start-obs-camera.sh YOUR_DEVICE_UDID
```

An already-running bridge keeps its selected device. Stop that bridge before changing the device selection. Find your device identifier in Xcode's Devices window; do not copy someone else's identifier from a log.

In the Mac preview, look for **Streaming from iPad over USB**, an increasing frame counter, and incoming fps near 30. The source is 1280×720. If it remains disconnected, check the iPad app, cable, trust state, and `iproxy` before debugging Teams.

## Enable and verify OBS

Use profile and scene collection **iPad USB Camera**, scene **iPad Camera**. The source **iPad USB Video** points to the local Mac bridge, not to your desktop or another webcam. Existing OBS collections are not replaced.

Approve OBS's installed camera extension when macOS requests it. Depending on macOS version, use:

- **General → Login Items & Extensions → Camera Extensions**, or
- **General → Login Items → Extensions → OBS → Show Detail**. In the tested app-grouped UI, the switch was described as **Provides additional functionality for media applications**.

Approve authentication yourself. Restart OBS after approval if needed. On the reference Mac, restarting loaded an installed update from OBS 32.0.4 to 33.0.3 and resolved its virtual-camera-process error.

Check these separately:

1. OBS shows live iPad video, not just the Mac preview window.
2. **Configure Virtual Camera → Output Type: Source → iPad USB Video**.
3. The button reads **Stop Virtual Camera**. If it says **Start Virtual Camera**, click it.

If OBS opened before the Mac relay, open the source's Properties and **Refresh cache of current page**, or use its **Refresh** control.

## Select the camera in Teams

1. Keep OBS and the Mac bridge running.
2. In Teams → Settings → Devices → Camera, choose **OBS Virtual Camera**.
3. Wait for the preview to settle. A briefly visible picture from the previous camera is not proof the new camera works.
4. If OBS has video but Teams turns black, fully quit and reopen Teams while OBS Virtual Camera remains running, then check Devices again.
5. Keep your existing microphone and speakers. This project does not transport audio.

A source frame rate near 30 and an OBS clock of 30 do not by themselves verify Teams. Confirm live video in Teams, including visible movement. The initial setup's black preview was resolved after direct-source routing and a Teams restart; a single root cause was not established.

## Use the iPad as the meeting display

1. In the iPad camera app, tap **Float camera for Sidecar**.
2. Switch to Sidecar and put the Mac Teams window on the iPad display.
3. Choose a shape under **Floating tile shape**, then keep the PiP tile visible during the meeting. Square crops the floating preview only; the Mac still receives the full widescreen image. Drag it to a corner away from meeting controls. Pinch outward to enlarge it, or inward to return to iPadOS’s minimum. iPadOS determines the actual footprint. Resizing the preview does not change the camera stream’s resolution or frame rate.
4. Keep the iPad unlocked. If the tile is stashed, closed, or another app takes the camera, iPadOS may interrupt capture.

Apple supports this through [camera access while multitasking](https://developer.apple.com/documentation/avkit/accessing-the-camera-while-multitasking-on-ipad) and [video-call PiP](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-for-video-calls). An invisible, unrestricted background camera is not promised.

## Finish and resume

Stop the camera in the iPad app when finished. Stop OBS Virtual Camera or quit OBS if you no longer need it. The Mac relay turns stale video black after one second. For the next meeting, start the camera/PiP and run the launcher again if the Mac components are closed.

See [troubleshooting](troubleshooting.md) and [agent-assisted setup](agent-setup.md) if a stage fails.

## Before each meeting

On the iPad, open iPad USB Camera, tap **Start camera**, then **Float camera for Sidecar**. Switch to Sidecar with the tile visible.

On the Mac, run `./scripts/start-obs-camera.sh` from the checkout. This starts the USB bridge, builds/opens the Mac receiver, and opens OBS with the dedicated profile and virtual-camera option. Keep the Mac receiver and OBS running during the meeting; minimizing their windows is fine. If OBS is already open, confirm its virtual camera is running. Then select **OBS Virtual Camera** in Teams and move the meeting window to the iPad display. There is no need to start an OBS broadcast or recording.

The receiver app by itself does not start OBS or the USB bridge. The launcher is the current convenience entry point. A future native-camera release is intended to remove the OBS dependency.

## Trying the status-only tile

In the iPad app, select **Status** under **Floating tile content**, start capture, float the tile, and switch to Sidecar. The tile shows camera activity and sent-frame count instead of the self-view. Leave it visible and confirm fresh moving video on the Mac. Select **Camera** to restore the floating self-view. On the reference M1 iPad Pro, the owner confirmed Status over Sidecar and a 20-second Mac-side check measured fresh physical-camera input at approximately 30 fps. This experiment uses the same system PiP window and its size/visibility limits; it does not create an interactive overlay or remove the need for a visible tile.

For the best overall footprint on the reference iPad, use **Square**. **Strip** requests a much thinner ratio but becomes wider, so thinner does not necessarily mean less covered area. Strip shows minimal status text. After changing shape, pinch inward again: iPadOS can retain the previous enlarged size. Position the tile in a corner; the app cannot enforce exact window dimensions.
