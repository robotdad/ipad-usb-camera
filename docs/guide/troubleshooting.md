# Troubleshooting by stage

Start at the first failing stage. Changing Teams settings cannot repair a disconnected iPad sender.

## Xcode does not see or run the app

- Install full Xcode and matching iOS platform/device support; Command Line Tools alone are insufficient.
- Unlock/pair/trust the iPad and use a data-capable USB cable.
- Choose a signing team and a unique bundle ID in the iPad target.
- Enable Developer Mode, restart the iPad, and confirm afterward.
- If first launch is blocked, trust your development profile in Settings → General → VPN & Device Management.
- Free provisioning expires in seven days; rebuild/reinstall then.
- Handle Mac keychain prompts with the appropriate Mac login/keychain password. Never put that password into a command or issue report.

## Mac bridge is disconnected

Keep the iPad camera app running, with the iPad unlocked. Ensure `iproxy` is running on port 28765. The receiver retries every two seconds, and **Connect / Reconnect** can restart a connection immediately.

With several connected iOS devices, stop the existing bridge and restart it with your iPad's UDID. Only one direct receiver can use the sender: do not run the preview, the `--live` check, and the native extension as competing direct clients.

## Camera pauses when leaving the iPad app

Start the camera, use **Float camera for Sidecar**, then switch to Sidecar. Keep the PiP tile visible. iPadOS can interrupt capture if the tile is stashed, closed, the iPad locks, or another app takes the camera. Return to the camera app to inspect its interruption status and resume.

A device must report multitasking-camera support. Removing the stop-on-background handler does not grant unrestricted background capture. Unsupported devices/environments may need the camera app to remain visible. Apple's supported PiP path is documented in [video-call PiP](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-for-video-calls).

## The floating tile covers meeting content

Try **Square** under **Floating tile shape** to request a 1:1 floating preview; use **Wide** for 16:9. The square preview crops locally while the Mac feed stays widescreen. Actual footprint depends on iPadOS.

Use the system pinch gesture: pinch outward to enlarge the tile and inward to return to the system minimum. Drag the tile into a corner away from meeting controls. On the reference iPad, the default tile was already the minimum: pinching could enlarge it but could not shrink it below its starting size. App-requested 240×135, 480×270, and 640×360 sizes did not visibly resize it, so the experimental preset buttons were removed. The camera stream keeps its existing resolution and frame rate.
Dragging the tile off-screen stashes it and interrupts camera capture. Keep the entire tile on-screen. There is no supported app control for removing the system's minimum size or making an invisible capture tile. The app cannot force a smaller window through the tested supported sizing API.

## Hide the floating self-view without stashing the tile

Select **Status** under **Floating tile content** in the iPad app. The visible tile shows session/connection information and the sent-frame count instead of your image. This was verified over Sidecar on the reference iPad with fresh USB input measured near 30 fps. The full camera image still goes to the Mac. **Camera** selects the floating self-view again. Status does not remove the system tile or allow background capture after it is stashed.

## Strip is too wide

A 6:1 strip request spreads the PiP window sideways. Use **Square** for the best overall footprint found on the reference iPad; choose Strip only when reducing height matters more than width. Pinch inward again after changing shape, because iPadOS can retain an enlarged width. A tested 2.4:1 Compact option became narrower when pinched but remained taller than Strip and did not improve on Square, so it was removed. These are aspect-ratio choices, not guaranteed pixel sizes. The outgoing video stays widescreen regardless of tile shape.

## The foreground app shows no preview area

Update to the current build. The inline UIKit camera view now declares a 16:9 size to SwiftUI; without an intrinsic or explicit size, the preview could collapse in the scrolling interface. Start the camera and check that the preview has a visible rectangle. A visible but black rectangle is a different rendering/capture issue; check the interruption message and Mac source freshness.

## Can capture continue with no visible app or tile?

A foreground app can capture even if its own preview is missing or hidden. That does not grant general background capture. Apple's [multitasking camera modes](https://developer.apple.com/documentation/avkit/accessing-the-camera-while-multitasking-on-ipad) cover visible PiP, Split View, Slide Over, and Stage Manager. The current app enables multitasking camera access when supported. The Sidecar combinations beyond PiP still need physical testing.

For this capture route, [fully backgrounded camera access is prohibited](https://developer.apple.com/documentation/avfoundation/avcapturesession/interruptionreason/videodevicenotavailableinbackground), and [stashing PiP interrupts capture](https://developer.apple.com/documentation/avkit/adopting-picture-in-picture-for-video-calls). An empty foreground preview is a presentation bug, not an alternative hidden-camera background mode.

## PiP is portrait or letterboxed

Use a current source build. Preview-layer orientation must be applied after the capture connection exists and again when PiP starts. This was fixed and verified by the original user; the stream uses landscape-right orientation (iPad top edge on the left). This does not imply arbitrary rotation is already fully supported.

## OBS is black, but the Mac preview works

Use the **iPad USB Camera** collection and the **iPad USB Video** source. Its URL is `http://127.0.0.1:28766/`. Refresh the source if OBS opened before the relay.

`/health` should report `cameraFresh: true`, an increasing `cameraFrames`, and at least one client when OBS has opened the stream. The HTTP relay intentionally outputs black after source video is stale for one second.

## OBS virtual camera will not start

Approve the installed extension in System Settings. macOS may list it by category (**Camera Extensions**) or by app (**Extensions → OBS → Show Detail**). The tested macOS UI called the switch **Provides additional functionality for media applications**.

Restart OBS after approval. OBS 32.0.4 reported that its virtual-camera system process could not be found on the reference Mac; after restarting into its installed 33.0.3 update, it started successfully. Do not disable system security or install a legacy camera plug-in as a workaround.

## Teams is black, but OBS shows video

1. Confirm the OBS button reads **Stop Virtual Camera**.
2. Open OBS's virtual-camera configuration and select **Source → iPad USB Video**.
3. Select **OBS Virtual Camera** in Teams.
4. Fully quit and reopen Teams while OBS Virtual Camera remains running.
5. Wait for the preview to settle and verify motion. A briefly cached frame from the previous webcam is not proof of a working OBS input.

That sequence restored the reference setup. Its single underlying cause was not established. A separate AVFoundation capture also verified that the OBS camera delivered non-black frames at 30 fps.

Do not join a meeting with other people merely to test this. Teams' device preview is the first check; any live meeting test needs the user's direction.

## It says 30 fps, but video looks slow

OBS's render clock and the relay's output timer can repeat frames. Measure `cameraFrames` from `/health` across elapsed time, or inspect the Mac's incoming frame counter. Source encoding, USB backpressure, device support, thermal state, and the client can reduce delivered fps.

The OBS virtual camera may advertise a different nominal mode from the 720p/30 source. Discover its supported modes before using a diagnostic capture tool; do not assume its device format equals the input source size.

## Before filing an issue

Include device model and OS/Xcode/OBS/Teams versions, the failing stage, whether Sidecar/PiP is in use, source freshness/fps, and relevant redacted errors. Do not include serials, UDIDs, account identifiers, credentials, chat screenshots, or camera video by default.
