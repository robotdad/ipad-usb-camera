# Native macOS camera extension

This component exposes the existing iPad USB stream as a Core Media I/O camera named **iPad USB Camera**. It is separate from the already-working Mac preview and iPad app.

## Current status

- The native camera extension and setup app compile without signing.
- JPEG-to-BGRA conversion, camera sample timing, output dimensions, and the disconnected black-frame path pass automated checks.
- **Installation is blocked by free-account signing.** Xcode reported:

  > Personal development teams, including “Marc Goodner”, do not support the System Extension capability.

- No native extension has been installed or activated, and Teams has not been verified with this extension.
- Existing USB preview and iPad signing remain unchanged.

## Build

Requires full Xcode and XcodeGen. To compile without signing:

```sh
./scripts/build-native-camera.sh --unsigned
```

With an eligible paid Apple Developer team configured in Xcode:

```sh
./scripts/build-native-camera.sh --team YOUR_APPLE_TEAM_ID
```

Signing still needs the team's System Extension and App Groups capabilities and appropriate provisioning. An unsigned or ad-hoc signed build cannot be used as a normal installable camera. This project does not disable system security checks.

After signing succeeds, install `DerivedDataNative/Build/Products/Debug/iPad USB Camera Setup.app` in `/Applications`. Open it, choose **Install Camera**, and approve the extension in System Settings → General → Login Items & Extensions → Camera Extensions. Subsequent activation and actual Teams compatibility must be verified on the Mac.

## Stream ownership

The camera extension connects directly to the USB bridge at `127.0.0.1:28765` while a camera client is using it. Keep the iPad camera app and USB bridge running, and **disconnect the separate Mac preview** first; the iPad supports one receiving connection at a time.

The extension publishes 1280×720 BGRA at 30 fps. It reconnects to the USB bridge every two seconds after a failure. A disconnected source or one that has not produced a new frame for one second outputs black, rather than preserving a stale camera image. Multiple camera clients share one source connection. Stopping the last client closes the USB connection.

Stable camera and stream UUIDs keep its identity consistent across launches. All stream/network state uses the provider's serial queue. Pixel buffers come from a bounded pool; allocation failures drop output frames instead of accumulating memory.

## Alternative with the free account

OBS is already installed on this Mac and includes a signed virtual-camera extension. That can be used as the final camera bridge without changing the iPad app. It remains a separate third-party component and requires the owner's approval to enable its camera extension.

## Migration from OBS

The OBS route uses the same iPad app and USB wire protocol. After eligible signing and camera activation, stop OBS Virtual Camera and quit the Mac relay/preview, then choose **iPad USB Camera** in Teams. Keep the USB bridge and iPad app (with visible PiP when using Sidecar) running. If switching back to OBS, release the native camera in Teams and start `scripts/start-obs-camera.sh`. Both receivers must not compete for the iPad’s single direct connection.
