# iPad USB Camera

**Make your second screen your camera, too.**

Put Teams on your iPad using Sidecar, and use that iPad's front camera for the meeting. Teams runs on the Mac; the iPad supplies the picture over USB.

[Project website](https://robotdad.github.io/ipad-usb-camera/) · [Set it up](docs/guide/setup.md) · [Roadmap](ROADMAP.md) · [Agent instructions](AGENTS.md) · [Vector artwork](https://robotdad.github.io/ipad-usb-camera/icons.html)

## Why this exists

Sidecar lets you use an iPad as another Mac screen, but doesn’t expose its camera to Mac apps. You can put Teams, Zoom, or another communication app on that display, yet the camera you’re looking toward is unavailable to it. A webcam on another display leaves you looking away from the people on screen.

This project adds the missing camera connection over USB. Keep the communication app on the Mac, move its window onto the iPad with Sidecar, and use that iPad’s front camera. Teams is verified with the current OBS bridge; other camera clients, including Zoom, still need testing.

This is a development prototype you can build yourself today. **There is no App Store release yet.** The working route uses OBS's signed virtual camera. Our own native camera extension is implemented but still needs eligible Apple Developer signing and real installation testing.

## What works today

- Front-camera video over a data-capable USB cable.
- 1280×720 source video, measured at about 30 fps on an M1 iPad Pro.
- A floating Picture in Picture camera tile while Sidecar is foregrounded.
- Local Mac preview and a dedicated OBS profile/scene collection.
- OBS Virtual Camera selected in Teams, with working video confirmed after a Teams restart.
- Automatic USB reconnect attempts and black output when source frames become stale.

Keep the floating camera tile visible. Stashing it or locking the iPad can pause capture. See [known limitations](docs/guide/troubleshooting.md#camera-pauses-when-leaving-the-ipad-app).

## What needs to run for a meeting

Keep the iPad camera app’s floating tile visible, and keep the Mac receiver, USB bridge, and OBS running. `./scripts/start-obs-camera.sh` starts the Mac pieces together; the receiver app alone does not. Open Teams normally, select OBS Virtual Camera, and move the meeting onto Sidecar. See [daily startup](docs/guide/setup.md#before-each-meeting).

## Build it before the Store release

You need a Mac, full Xcode, an iPad, a USB data cable, a free Apple Account for signing the iPad app, Homebrew, and OBS. The reference setup uses iPadOS 18.7.8 on a 12.9-inch M1 iPad Pro; other devices need validation, especially for camera multitasking.

```sh
git clone https://github.com/robotdad/ipad-usb-camera.git
cd ipad-usb-camera
brew install libusbmuxd xcodegen
./scripts/open-ipad-project.sh
```

In Xcode, sign in with your Apple Account, select your **Personal Team**, select the connected iPad, and Run. You must enable Developer Mode, trust the development profile if prompted, and allow camera access on the physical iPad. Free signing expires after seven days.

Then:

1. On the iPad, tap **Start camera**, then **Float camera for Sidecar**. Switch to Sidecar and keep the tile visible.
2. On the Mac, run `./scripts/start-obs-camera.sh`.
3. Approve OBS's camera extension if needed. In OBS, use the **iPad USB Camera** profile/collection and verify **Stop Virtual Camera** is shown.
4. In Teams → Settings → Devices → Camera, choose **OBS Virtual Camera**. If its preview stays black, fully quit and reopen Teams while OBS remains running.

Use your usual Mac microphone and speakers. This project currently transports video only. Follow the [complete setup guide](docs/guide/setup.md), including prerequisites and approval screens, rather than relying on this quick start alone.

### Working with an agent

Give your agent this repository and ask it to read [AGENTS.md](AGENTS.md), then follow [the agent-assisted setup brief](docs/guide/agent-setup.md). Signing, device trust, Developer Mode, and certain macOS approvals require your own interaction. Agents should verify actual incoming camera frames and settled Teams video, not only a selected camera name or an OBS preview.

## How the pieces fit

```text
iPad camera + visible PiP
        │  JPEG video / USB
        ▼
iproxy → Mac receiver → local OBS relay → OBS Virtual Camera → Teams
```

The app listens only on the iPad's loopback interface. `iproxy -l` forwards through USB to the Mac's loopback port 28765. The Mac bridge serves the OBS input on loopback port 28766. The relay is not a cloud service and does not expose the camera on the LAN.

The camera software does not save images. OBS and Teams can record or transmit video according to their own settings and your actions. See [privacy](PRIVACY.md) and [architecture](docs/guide/architecture.md).

## Development and verification

```sh
./scripts/test.sh
./scripts/build-native-camera.sh --unsigned
```

`swift run CameraChecks --live` checks a physical iPad stream, but needs the iPad's single direct connection: disconnect the Mac bridge before running it. [Development guide](docs/guide/development.md) covers projects, signing, tests, website checks, and changes that need hardware verification.

[VALIDATION.md](VALIDATION.md) distinguishes observed results from remaining checks. No camera images need to be recorded or committed to verify the pipeline.

## The native camera and App Store path

The iPad app works with a free Personal Team. Registering our own macOS camera extension requires an eligible paid Apple Developer team. Its unsigned build and pixel-buffer checks pass; activation and Teams use still need verification.

When signing is available, keep the iPad app and USB bridge, replace the Mac/OBS output stage with our native camera, and select **iPad USB Camera** in Teams. [Migration instructions](NativeCamera/README.md) are already included.

The [USB sandbox assessment](docs/guide/mac-app-store-assessment.md) found a concrete blocker for the current Mac App Store route. The preferred distribution direction is an iPad Store app plus a signed, notarized direct Mac download.

The [roadmap](ROADMAP.md) covers native signing, reliability, an installer-quality Mac companion, TestFlight, App Store review, privacy disclosures, icons, and the Mac distribution/sandbox decisions that must be resolved before promising a Store release.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md). Report issues with device/OS/app versions and the failing stage; redact account and device identifiers. Please do not upload camera recordings as a default diagnostic.

MIT licensed. Apple, iPad, Sidecar, Microsoft Teams, and OBS are names of their respective owners; this project is independent.
