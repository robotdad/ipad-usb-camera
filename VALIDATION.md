# Validation

This is an initial prototype, not yet a verified iPad webcam.

- A physical iPad is visible on this Mac's USB bus.
- Xcode 27.2 is installed. An unsigned ARM64 device build succeeded against the iOS 27.2 SDK, with an iOS 16 deployment target. Signing and physical-device testing remain pending.
- Free-account signing requires the owner to add an Apple Account to Xcode, choose their Personal Team, and enable Developer Mode on the iPad.
- Real camera capture and the loopback-only listener through usbmux must be tested on the iPad.
- Teams virtual camera support is outside this first milestone.

## Mac checks completed

- Release Mac receiver build succeeded using the installed Command Line Tools.
- Generated Xcode project passed plist syntax validation.
- iPad Swift source compiled successfully against the iOS device SDK without signing.
- Framing checks passed for every packet split, one-byte chunks, combined frames, and invalid headers/lengths.
- Integration checks passed using real JPEG images sent over a loopback TCP connection into the production Mac receiver, including disconnect and reconnect.
- Mac app launched and its preview/controls were visually inspected.

GitHub Actions builds the iPad app against the simulator SDK without signing, in addition to running the Mac checks. Its result must be checked separately; it does not exercise physical camera capture or USB.

- USB bridge smoke check reached the attached iPad and received `Connection refused`, consistent with the camera app not being installed/running yet. This confirms device reachability, not video streaming.

## Device installation preparation

- Connected hardware reports iPad Pro 12.9-inch (5th generation), running iPadOS 18.7.8, paired over a wired connection.
- Developer Mode was disabled at the latest device check.
- Xcode initially had no Apple Account signed in. The owner needs to sign in and choose their free Personal Team for signing.
- Mac framing and receiver integration checks passed again using full Xcode.
