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
