# iPad USB Camera

Use an iPad's front camera in Teams on the Mac over USB, including while the iPad displays Teams through Sidecar.

Current path: **iPad camera → USB → Mac bridge → OBS Virtual Camera → Teams**. Camera traffic stays local. The iPad does not need Teams, Intune, an App Store release, or a paid developer account.

The native macOS camera extension is also preserved for switching away from OBS after obtaining eligible Apple Developer membership.

## Meeting setup

1. Connect the iPad to the Mac using a data-capable USB cable.
2. Open **iPad USB Camera** on the iPad and tap **Start camera**.
3. Tap **Float camera for Sidecar**, then switch to Sidecar and place the Mac's Teams window on that display.
4. **Keep the floating camera tile visible.** Hiding/stashing it, locking the iPad, or another app taking the camera can interrupt capture.
5. Start the Mac bridge and OBS with:

   ```sh
   cd ~/Source/ipad-usb-camera
   ./scripts/start-obs-camera.sh
   ```

6. OBS should use profile/scene collection **iPad USB Camera**, scene **iPad Camera**, and show **Stop Virtual Camera**, indicating that the camera is running. Its virtual-camera output is set to **Source → iPad USB Video**.
7. In Teams → Settings → Devices → Camera, select **OBS Virtual Camera**. Use your normal Mac microphone and speakers.

The USB bridge, Mac bridge, and OBS must remain running. The camera target is **1280×720 at 30 fps**; physical incoming frames were measured at 29.9 fps with PiP/Sidecar active. OBS is also configured for 30 fps.

OBS uses a dedicated collection and profile. The setup script does not replace existing collections or overwrite an existing iPad collection. It starts the virtual camera; it does not start recording or broadcast to a streaming service.

## PiP and Sidecar

The app uses Apple's video-call Picture in Picture support with multitasking camera access on supported iPads. Removing the original stop-on-background handler alone would not satisfy iPadOS's camera rules. The small PiP camera tile keeps the camera visible while another app, including Sidecar, is foregrounded.

The app supports Split View/Stage Manager as well. A device that does not report multitasking camera support displays a warning. Apple can pause the camera when PiP is stashed; keep it visible throughout the meeting.

The video stream uses landscape-right orientation (iPad top edge on the left). The PiP preview now explicitly applies the same orientation after its capture connection exists. A full camera preview is available in the iPad app.

## OBS approval and troubleshooting

On this Mac's macOS version, camera-extension approval was under **System Settings → General → Login Items → Extensions → OBS → Show Detail**, with the switch described as **Provides additional functionality for media applications**. Other macOS versions group it under **Camera Extensions**. Approval/authentication must be completed by the owner.

After approval, restarting OBS loaded the installed update to OBS 33.0.3 and allowed its virtual camera to start. OBS 32.0.4 previously reported that the virtual camera system process could not be found.

- **Black picture:** check the iPad app, visible PiP tile, USB cable, and Mac bridge status. Video intentionally turns black after one second without new source frames.
- **OBS stays black although the Mac preview works:** select **iPad USB Video** in OBS and click **Refresh**. This is especially useful if OBS opened before the Mac relay was available.
- **Connection loss:** the Mac bridge retries the iPad connection every two seconds. **Connect / Reconnect** is also available.
- **Teams preview is black while OBS has video:** ensure OBS virtual-camera output is **Source → iPad USB Video**, then fully quit and reopen Teams while OBS Virtual Camera remains running. Switching cameras alone did not resolve the initial black preview; it worked after the Teams restart.
- **OBS Virtual Camera is missing from Teams:** make sure the OBS camera extension is enabled and its virtual camera is running. Reopen Teams if its device list has not refreshed.
- **Free-account app expired:** rebuild/reinstall from Xcode using your Personal Team. Free provisioning expires after seven days.

## Direct iPad installation / development

Requires full Xcode, iPadOS 16+, a paired/trusted iPad with Developer Mode enabled, and an Apple Account in Xcode. Current hardware verification used an M1 iPad Pro with iPadOS 18.7.8.

```sh
brew install libusbmuxd xcodegen
xcodegen generate --spec project.yml
open iPadUSBCamera.xcodeproj
```

Choose your Personal Team under Signing & Capabilities, select the physical iPad, and Run. Approve signing on the Mac and trust the developer profile on the iPad if prompted. No signing credentials are committed.

`project.yml` is the reproducible iPad project definition. Generating it may require reselecting your signing team locally.

## Checks

```sh
./scripts/test.sh
swift run CameraChecks --live
./scripts/build-native-camera.sh --unsigned
```

The default checks cover TCP framing, real JPEG decoding through the receiver, camera pixel/sample formats, and the OBS HTTP relay including stale-video replacement with black. The `--live` check takes the single direct iPad connection, so disconnect the Mac preview/relay before using it.

The Mac relay publishes local-only input at `http://127.0.0.1:28766/` for OBS's browser source, with JPEG frames at `/stream.mjpeg`. It serves no camera images to the LAN, limits clients and in-flight sends, and saves no images. `/health` reports source frame counts/freshness for verification; the relay's output clock does not substitute for measuring incoming camera fps.

## Switch to our native camera later

See [native camera setup](NativeCamera/README.md). The native camera source, setup app, reproducible Xcode project, and build script remain in the repository. It consumes the same iPad USB stream, now at 30 fps.

After enrolling an eligible paid Apple Developer team:

1. Add the team in Xcode and build with `./scripts/build-native-camera.sh --team YOUR_APPLE_TEAM_ID`.
2. Install the signed setup app in `/Applications`, activate the camera, and approve it in System Settings.
3. Stop OBS Virtual Camera and quit the Mac preview/OBS relay to free the iPad connection. Keep the iPad app and USB bridge running.
4. Select **iPad USB Camera** in Teams and verify its preview.

The native extension has passed unsigned compilation and pixel-buffer tests; installation and actual Teams use remain pending eligible signing. No changes to system security checks are used.

## Layout

- `iPadCamera/`: capture, JPEG encoding, USB server, and PiP UI.
- `ReceiverCore/`, `MacReceiver/`: Mac receiver and preview.
- `FrameRelay/`: local OBS bridge.
- `CameraFrames/`, `NativeCamera/`: future native virtual camera.
- `Shared/`: length-prefixed JPEG protocol (`IPJC`, UInt32 big-endian length, payload; 4 MiB limit).
- `Checks/`: protocol, receiver, pixel, relay, and live checks.
- `VALIDATION.md`: observed results and remaining limits.
