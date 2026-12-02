# Architecture

## Current OBS route

```mermaid
flowchart LR
    A["iPad capture + visible PiP"] -->|JPEG frames| B["iPad loopback :28765"]
    B -->|USB / usbmux| C["iproxy -l / Mac :28765"]
    C --> D["ReceiverCore + Mac preview"]
    D --> E["Loopback HTTP relay :28766"]
    E --> F["OBS browser source"]
    F --> G["Signed OBS Virtual Camera"]
    G --> H["Teams on the Mac / displayed through Sidecar"]
```

Sidecar carries the Mac's display to the iPad. It is separate from the camera's USB transport. The software does not install Teams on the iPad or sign the iPad into a work account.

## Capture and multitasking

`iPadCamera/CameraStreamer.swift` captures the front camera with AVFoundation, requests a 1280×720 session, sets a 30 fps device frame duration where supported, and JPEG-encodes frames. A timing gate limits output near 30 fps; backpressure can reduce the delivered rate.

Only one direct receiver is accepted. The sender reserves a single in-flight send slot before encoding, so it drops work when the connection is busy rather than accumulating frames.

`PictureInPicture.swift` uses AVKit's video-call PiP controller and capture preview layers. The session enables multitasking camera access only when the environment reports support. The app uses the background media capability for PiP; it does not play silent audio or claim a VoIP mode to evade suspension. The user must keep the tile visible. Interruption notifications explain pauses, and iPadOS can resume the retained capture request when access returns.

The video-call controller offers Square (180×180 preferred content points, default), Wide (240×135), and Strip (300×50). The shape selection is remembered locally. iPadOS can retain an enlarged size across shape changes; pinch inward again to compare minimum sizes. An experimental 2.4:1 Compact ratio was removed after the owner found no overall improvement over Square, even after pinching. AVKit/iPadOS determines final dimensions; a thinner ratio can make the window much wider rather than reduce its area. Strip uses a minimal horizontal status layout with an icon, activity label, and sent-frame count; Square/Wide retain the fuller status detail. Status layout also adapts to short actual bounds to avoid clipping. In Camera content mode, shape affects only the local preview’s centered crop; it does not change capture/output connections, encoding, or the widescreen Mac feed. Earlier absolute-size requests at a fixed 16:9 aspect ratio had no visible effect and were removed. Aspect ratio is a separate preference supported by Apple's [content controller sizing documentation](https://developer.apple.com/documentation/avkit/avpictureinpicturecontroller/contentsource-swift.class/activevideocallcontentviewcontroller).

The inline UIKit preview supplies an explicit 16:9 preferred size through SwiftUI’s `UIViewRepresentable.sizeThatFits`, so it has visible height inside the scrolling app UI. Capture and preview presentation are separate: a collapsed/blank preview does not itself mean the capture session has stopped.

The stream and preview use landscape-right orientation. Preview connections can appear after their views are created, so orientation is reapplied during layout/PiP startup. Do not regress this into a one-time setup before the connection exists.

## USB protocol

The iPad listener binds `127.0.0.1:28765`. `iproxy -l` selects USB transport and forwards to the device. The Mac listener also binds loopback. Neither endpoint advertises a LAN service.

| Field | Size | Meaning |
| --- | --- | --- |
| Magic | 4 bytes | ASCII `IPJC` |
| Length | 4 bytes | Unsigned, big-endian JPEG byte length |
| Payload | Length bytes | One JPEG image |

Valid payloads are 1 byte through 4 MiB. TCP chunk boundaries have no relation to frame boundaries: parsers must handle partial headers, partial images, and combined frames. No audio, timestamps, authentication handshakes, or compression negotiation are currently part of this protocol.

## Mac receiver and OBS relay

`ReceiverCore` owns its network state on a serial queue, decodes/validates frames, updates the preview on the main queue, and hands original JPEG bytes to `FrameRelay`. Connection generations prevent cancelled callbacks from modifying a newer connection. Explicit disconnect cancels retries; connection failure schedules a retry after two seconds.

`FrameRelay` serves:

| Route | Purpose |
| --- | --- |
| `/` | A minimal camera-only HTML page for OBS's browser source |
| `/stream.mjpeg` | Multipart JPEG stream with `ipad-frame` boundaries |
| `/health` | Camera freshness, incoming frame count, and active streaming-client count |

It binds only `127.0.0.1:28766`, limits client count/request size, and keeps one pending frame per streaming client. Its 30 fps output clock may repeat source frames. After one second without a new source frame, it outputs black. Slow clients are disconnected instead of buffering indefinitely.

Measure **incoming** fps using `cameraFrames` over elapsed time, or the Mac preview. OBS's render clock alone is not a camera throughput measurement. No camera images are persisted by these components.

## Future native route

The `NativeCamera` system extension registers a stable Core Media I/O device and stream, then consumes the same direct USB input while camera clients use it. `CameraFrames` converts JPEG to bounded-pool BGRA pixel buffers and constructs host-clock-timed sample buffers. Source loss becomes black output.

This is an alternative output stage, not another concurrent consumer of the iPad. Quit the Mac preview/OBS relay before the native extension connects. Native signing/activation are unverified beyond the free-team rejection and unsigned builds. See [native setup](../../NativeCamera/README.md) and [roadmap](../../ROADMAP.md).

## Boundaries

- Development signing, user camera permissions, system-extension approval, and App Store review are separate mechanisms.
- The Mac preview can be locally signed; our native camera install requires a capability unavailable to a free Personal Team.
- OBS and Teams are separate applications with their own privacy, recording, and update behavior.
- This is video-only. Adding microphone transport requires a separate design for consent, clocking, synchronization, echo, and routing.

## Status-only floating tile experiment

The iPad app can switch the floating content between **Status** and **Camera**. Status uses a UIKit camera icon and labels for session activity/interruption, connection status, and frames sent. It explicitly detaches the floating preview layer from its capture session and removes it from the content hierarchy. The inline foreground preview and capture/USB pipeline are independent and retain their existing behavior.

Telemetry is observed directly from the capture model on the main queue, so the tile does not depend on the foreground SwiftUI body being redrawn. An interrupted session is labeled paused. Shape selection still applies to either content mode. The tile remains noninteractive and must stay visible. Replacing its self-view does not establish support for hidden capture, arbitrary floating app controls, or App Store approval; measure incoming source frames with relay health when evaluating it.
