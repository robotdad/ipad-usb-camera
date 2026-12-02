# Mac App Store USB assessment

Assessed December 2, 2026 on macOS 27.2.1. **The current USB transport is blocked by App Sandbox. Do not commit to a Mac App Store release with this transport unchanged.** This is an observed technical blocker, not an App Review decision or proof that every possible USB design is impossible.

## What was tested

`iproxy` uses libusbmuxd to connect to Apple's Unix-domain socket at `/var/run/usbmuxd`, then opens a tunnel to the iPad. It does not access the iPad through an ordinary IOKit USB-device API. See the [upstream implementation](https://github.com/libimobiledevice/libusbmuxd/blob/master/src/libusbmuxd.c).

A small isolated Swift probe performs that same initial socket connection and a read-only ListDevices request. It never opens the iPad camera stream, logs device identifiers, or saves imagery. A separate connection to the existing Mac loopback relay tests network permission without taking the iPad's single direct connection.

Run from the repository on a Mac with Xcode and an attached iPad:

```sh
./scripts/check-usb-sandbox.sh
```

Keep the normal Mac companion running if you want the relay control to succeed. The script builds ad hoc signed diagnostic apps, verifies their signatures, and prints/saves `.build/sandbox-audit/results.json`. It does not alter production app entitlements or system security settings. Diagnostic app containers may be created under your user Library.

| Probe configuration | Loopback relay connection | usbmuxd socket connection |
| --- | --- | --- |
| Unsandboxed baseline | Succeeded | Succeeded; USB device enumeration replied |
| App Sandbox + outgoing/incoming network | Succeeded | Denied, errno 1 (`EPERM`) |
| Same + USB entitlement | Succeeded | Denied, `EPERM` |
| Same + narrow temporary read/write path exceptions for both socket path spellings | Succeeded | Denied, `EPERM` |

Sandboxed probes reported a home directory inside their app container. The baseline enumerated one USB device. Only counts and errors were retained. The working camera bridge remained separate throughout the probes.

## What the result means

Apple's [USB entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.usb) permits access through USB device APIs; it did not authorize this daemon socket in the test. Merely embedding iproxy does not solve that permission: Apple's [embedded helper guidance](https://developer.apple.com/documentation/xcode/embedding-a-helper-tool-in-a-sandboxed-app) requires a command-line helper to inherit its containing app's sandbox.

The Homebrew iproxy binary also references libraries under Homebrew paths. A release needs a self-contained dependency/signing/license plan rather than relying on that development installation. Repackaging dependencies would not remove the demonstrated socket denial.

Mac Store requirements include sandboxing, self-contained installation, and public APIs. See [App Review Guidelines 2.4.5 and 2.5.1](https://developer.apple.com/app-store/review/guidelines/). Access to the usbmux protocol also needs an Apple-supported API/distribution assessment; a successful local connection alone would not settle review eligibility.

## Distribution recommendation

Proceed toward an iPad App Store app and a Developer ID signed, notarized Mac companion distributed directly, for example through GitHub Releases. Both still need their normal release checks and review where applicable. Free-account source setup remains available until signing and distribution are ready.

Keep Mac App Store distribution as a research gate. Before revisiting it, obtain Apple developer guidance on a supported sandbox-compatible Mac-to-iPad USB transport, implement that route, and repeat an end-to-end sandboxed camera test. No temporary exception has been established here as an approved solution. No private entitlement, sandbox bypass, privileged bridge, or requirement to disable security is part of the proposed route.

Paid membership can enable the native camera extension's signing path, but does not itself remove this USB sandbox blocker. The native output camera and the USB input transport are separate concerns. Native camera activation still needs its own real verification.
