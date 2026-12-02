# Validation

## Physical iPad USB stream — verified December 2, 2026

- Hardware: iPad Pro 12.9-inch (5th generation), iPadOS 18.7.8, connected to the Mac by USB.
- Built the iPad app with Xcode 27.2 and installed it directly using a free Personal Team. No App Store submission.
- The owner enabled Developer Mode, approved Mac signing prompts, trusted the developer profile on the iPad, and allowed camera access.
- USB transport: `iproxy -l` forwards Mac loopback port 28765 to the iPad's loopback listener. Network devices are excluded by `-l`; neither app listens on the LAN.
- Two separate live checks decoded 63 physical camera frames each through the production Mac receiver: **1280×720**, measured **15.1 fps** and **15.0 fps**.
- The Mac preview then displayed the live image. Its UI reported **Streaming from iPad over USB**, **15 fps**, and an increasing counter (130 frames at the last UI check).
- Test checks did not save any camera images. The live preview and USB bridge were left running.

## Build and local checks

- Signed ARM64 iPad device build succeeded against the iOS 27.2 SDK, targeting iOS 16 and later.
- Release Mac preview build succeeded.
- Generated Xcode project passed plist syntax validation.
- Framing checks passed for every packet split, one-byte chunks, combined frames, and invalid headers/lengths.
- Synthetic-JPEG integration checks passed through the production receiver over loopback TCP, including disconnect and reconnect.
- Physical camera streaming was independently verified with `swift run CameraChecks --live`.

## Limits and follow-up

- This milestone provides a Mac preview. A virtual camera selectable in Teams is not implemented yet.
- Physically unplugging/reconnecting the cable, extended runtime, and background/resume behavior have not been acceptance-tested on the iPad.
- Stop/start or switching receivers may require **Connect / Reconnect** in the Mac preview. The iPad accepts one receiver at a time.
- Free Personal Team provisioning expires after seven days. Rebuild and reinstall when needed.
- Personal signing-team selection remains local to this checkout; no certificates, private keys, or provisioning profiles are committed.
- GitHub Actions is configured for unsigned simulator builds and Mac checks. Queued remote checks were superseded by local Xcode/device verification; no CI success is claimed.

## Native Teams camera development

- Added a native Core Media I/O camera extension and an activation/removal app.
- Native host and extension built successfully without signing.
- JPEG conversion to 1280×720 BGRA, camera sample timestamp/duration, and black fallback output passed checks in `CameraChecks`.
- Signed build with the existing free Personal Team was rejected by Xcode because Personal Teams do not support the System Extension capability.
- Native camera installation, activation, multi-client behavior, and video in Teams remain unverified. No security protections were changed.

## OBS, 30 fps, and Sidecar update — December 2, 2026

- Installed iPad app version 0.3.0 with 30 fps capture, multitasking camera access, video-call PiP, and background media support. Removed the explicit stop-on-leaving-app handler.
- The owner confirmed the PiP tile stayed visible while Sidecar was in use. The Mac still received the correct landscape stream.
- Measured incoming physical-camera frames at **29.9 fps** over two seconds, then **301 frames over 10.06 seconds (29.9 fps)** with every sampled source-freshness check true. These counts are before the OBS output clock.
- The owner reported a portrait/letterboxed PiP tile. A fix now applies landscape orientation once the preview connection exists and when PiP starts, and uses a landscape video-call view size. Built and installed; the owner subsequently confirmed that the floating tile is fixed.
- Added a local-only OBS relay on 127.0.0.1:28766 with multipart JPEG, bounded clients/in-flight sends, a 30 fps output clock, and black output after one second without new camera frames.
- HTTP relay checks verified that the original camera JPEG is delivered and a stale source becomes a decoded black image.
- The Mac receiver automatically reconnects after failures. Source frames were observed arriving again after restarting the Mac bridge.
- Created the separate OBS profile and scene collection **iPad USB Camera**, with only the local browser video source, 1280×720 canvas/output, and 30 fps. Other scene collections were retained.
- The owner approved OBS's installed extension using the macOS 27 app-grouped Extensions UI. OBS 32.0.4 could not find its virtual-camera process; after restarting, OBS loaded version 33.0.3 and successfully started the virtual camera.
- `systemextensionsctl` confirmed OBS 33.0.3's camera extension is activated and enabled. OBS showed **Stop Virtual Camera**.
- Selected **OBS Virtual Camera** in Teams → Settings → Devices, and a camera preview was visible. No meeting was joined and no message was sent.
- Confirmed the relay had an OBS streaming client and fresh physical-camera frames after the final restart/refresh.
- Signed iPad build, Mac release build, protocol/receiver/pixel/relay checks, and the native extension's unsigned build passed.
- Native camera source, project, setup app, and signing script remain available. The native format is now 30 fps; actual activation still requires eligible Apple signing.

## Teams black-preview follow-up

- The owner reported black Teams video despite working pictures in the Mac bridge and OBS. Reproduced the black preview after allowing the initial camera-switch transition to settle.
- Set OBS Virtual Camera output to **Source → iPad USB Video** and reopened the OBS camera in Teams. Switching cameras alone still returned to black.
- Fully quit and reopened Teams while the OBS virtual camera stayed running. The owner subsequently reported that it was working.
- Saved the direct-source route in the OBS setup script and added the Teams restart step to troubleshooting. This sequence restored the result; a single underlying cause was not established.
- The owner also confirmed the PiP landscape fix works.

- Independently captured OBS Virtual Camera through AVFoundation into a null output: 90 frames over three seconds at 30 fps, with changing, non-black luma measurements. No video file was saved. This confirms the signed virtual camera delivers actual picture frames to a camera client, beyond OBS’s internal preview.

## Documentation, artwork, and public website

- Added a complete source-build setup guide, agent-assisted brief, architecture, troubleshooting, development guide, contribution notes, current privacy notes, and AGENTS.md.
- Added a staged roadmap for reliability, native signing/activation, product/TestFlight preparation, and review-dependent App Store/Mac distribution.
- The owner authorized public source and MIT licensing. The repository is public; credentials and local signing-team selection are not included in this documentation change.
- Created original SVG icon studies. The selected direction is Loopback in graphite with a simplified USB-C shape. App icons have not been applied.
- Added a buildless GitHub Pages site under docs/, including the origin/use case, source setup, roadmap, FAQ, and vector-art review/download page.
- Local site/document links, HTML anchors/assets, and vector XML checks passed. Icon masters contain editable shapes rather than embedded bitmap artwork.
- Browser checks confirmed loaded imagery, responsive layouts without horizontal overflow, working command-copy feedback, FAQ expansion, and no logged browser errors during those checks.
- Existing protocol/receiver/pixel/relay checks passed after the setup helpers were updated to prefer full Xcode without a global tool switch.
- GitHub Pages reported a successful build/deployment at https://robotdad.github.io/ipad-usb-camera/. This does not claim any App Store submission or native camera activation.

## Graphite branding and setup copy — December 2, 2026

- Exported the approved Loopback SVG masters into the iPad asset catalog and Mac ICNS; repeatable export script is included.
- Signed iPad device build succeeded; updated app installed and launched on the reference device. Compiled bundle includes AppIcon and version 0.3.0 (3).
- Mac release build succeeded with its bundled ICNS; ad hoc signature verified. Reopened the rebuilt companion and observed fresh incoming camera frames through relay health.
- Local website link/SVG checks and shell syntax checks passed. Visually checked the revised desktop and narrow layout; the narrow page had no horizontal overflow. Removed the personal origin quote and illustration caption, and documented daily startup and distribution choices.
- This is a local development build, not a notarized public binary release. No new Teams or Zoom acceptance test was performed for this branding-only change.

## USB App Sandbox assessment and Dock icon — December 2, 2026

- Tested an isolated Swift probe against `/var/run/usbmuxd` on macOS 27.2.1. Unsandboxed connection and USB enumeration succeeded. Sandbox + network, sandbox + network + USB, and a diagnostic variant with narrow temporary socket-path file exceptions all failed socket connect with EPERM (1). Loopback connections succeeded in all variants.
- Verified diagnostic signatures and observed container home paths for sandboxed probes. No direct camera connection, device identifiers, or imagery were used in the reports. The result blocks the current transport unchanged in a sandboxed Store build; it does not establish an App Review decision or rule out a future supported transport.
- Added the repeatable sandbox probe, detailed assessment, and distribution recommendation to the roadmap.
- The previous Mac bundle contained the ICNS but the owner reported a stale/generic Dock icon. Added an application delegate that explicitly sets the running application's icon from its bundled ICNS at launch. Mac release build and signature verification passed; reopened the companion, refreshed its OBS source, and confirmed fresh source frames with a relay client. Owner-visible Dock confirmation remains separate from build validation.

## Floating tile minimum-size investigation — December 2, 2026

- Built and installed an experimental iPad UI with 240×135, 480×270, and 640×360 landscape preferred-content sizes. Signed device build succeeded; relay health measured 29.9 incoming source fps with fresh video and an OBS client.
- The owner tested on the reference iPad: Compact matched the previous default, the preset buttons made no visible difference, and pinching could enlarge but could not shrink below the initial size. The tested absolute size hints are therefore not usable as size presets on this setup.
- Removed the ineffective size controls, retained a small landscape content preference, and added accurate pinch/corner-placement guidance. The cleaned-up signed device build and documentation checks passed. No claim is made that the tile can shrink below the observed system minimum or remain capturing while stashed.

## Square tile and inline preview layout — December 2, 2026

- Added a remembered Square/Wide floating-preview shape using AVKit preferred content aspect ratio. Square crops only the preview layer; the capture output and encoder retain their existing widescreen settings. Absolute tile dimensions remain under iPadOS control.
- The owner reported no foreground preview rectangle at all, only text/buttons. Added an explicit 16:9 `UIViewRepresentable.sizeThatFits` result so the UIKit preview reserves height in its scrolling SwiftUI parent. This addresses the layout failure; it is distinct from a visible but black preview.
- Signed iPad device build succeeded, and the updated app installed/launched. Documentation link checks passed. The owner subsequently confirmed that the update works, covering the restored preview and Square tile workflow. Exact tile dimensions and covered area were not measured. Relay health also confirmed fresh camera frames with an OBS client.
- Reviewed Apple's foreground/multitasking/background capture documentation. No supported invisible-background capture route was established; alternate visible multitasking layouts with Sidecar remain untested.

## Status-only floating tile — December 2, 2026

- Added Status/Camera floating content choices with a remembered selection. The test build defaults to Status when no selection exists. Status contains only UIKit icon/labels and live camera/session/connection/frame-count information; the floating video-preview layer is removed and detached from the capture session in this mode. The foreground inline preview is independent.
- Signed iPad device build succeeded and the app was installed/launched. The owner selected Status, floated it over Sidecar, and confirmed that the status display replaced the self-view and its sent-frame counter continued increasing.
- Measured physical-camera input at the Mac relay for 20 seconds while the owner left Status visible over Sidecar. Four five-second intervals measured **30.0, 29.9, 29.9, and 30.2 source fps**. Every sample reported fresh camera frames and one OBS relay client. This verifies continuing USB camera video beyond an animated tile or relay output clock.
- No camera images or recordings were saved. Capture settings, wire framing, stale-frame behavior, and OBS routing were unchanged. The Camera fallback compiles but switching back during an active PiP session was not separately acceptance-tested in this experiment.
- Status-only PiP is a verified local behavior on the reference iPad, not a claim of App Store review acceptance, arbitrary floating controls, invisible capture, or support for stashed/closed PiP. The tile must remain visible.

## Strip footprint experiment — December 2, 2026

- Added a 6:1 Strip shape request with a compact status layout: camera icon, activity label, and sent-frame count, without the longer connection-detail text. Status layout adapts to short bounds to avoid clipping.
- The owner confirmed Strip was readable and continued streaming over Sidecar, but reported that its width exceeded the earlier portrait tile. A thinner shape did not establish a smaller overall footprint.
- Tested a 2.4:1 Compact shape. iPadOS initially retained the previous width and made it taller. Pinching inward reduced its width, but the owner still found it taller than Strip and no better overall than Square. Removed Compact rather than retaining an ineffective option; Square remains the default and Strip remains a height-priority alternative.
- A five-second Mac relay measurement after the experimental update reported fresh source frames at 30.1 fps with an OBS client. Camera capture/output settings were unchanged. Signed cleanup build and documentation checks passed; cleanup was installed/launched. No exact system tile dimensions were measured, and no smaller-than-system-minimum claim is made.
