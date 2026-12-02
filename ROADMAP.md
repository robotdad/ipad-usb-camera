# Roadmap: from personal setup to Store-ready apps

This is a sequence of release gates, not a dated release promise. Working prototype features are distinct from implementation-only work and future review-dependent distribution.

## Available today — source-build preview

- [x] Front-camera video over USB to a native Mac preview.
- [x] A 1280×720 source at about 30 fps on the reference M1 iPad Pro.
- [x] Visible video-call PiP while using Sidecar, including the landscape preview fix.
- [x] Local OBS bridge, dedicated collection/profile, signed OBS Virtual Camera, and Teams setup.
- [x] Receiver reconnect attempts and black output after stale camera input.
- [x] Agent-assisted setup instructions, maintenance guidance, public source, MIT license, and project website.
- [x] Native camera-extension code, unsigned build, and pixel/sample-buffer checks.
- [ ] Native camera signing, activation, and actual camera-client acceptance tests.

## Gate 1 — reliable daily use

Goal: someone other than the author can start a meeting without development-session intervention.

- Validate on additional iPad models and OS versions; explicitly document which support camera multitasking/PiP.
- Test long meetings, thermal/power behavior, cable disconnect/reconnect, hubs, device lock, PiP stashing/restoring, Sidecar transitions, and another app taking the camera.
- Make startup/shutdown and connection status consistent across the iPad, bridge, and output camera. Avoid frozen/stale pictures.
- Automate incoming-fps measurement and verify latency, orientation, and resource use. Evaluate H.264 or a more efficient codec only with measured improvement and a protocol migration plan.
- Cover multiple attached devices and clear device selection. Preserve users' OBS configurations.
- Test Teams restart and camera-switch behavior on clean accounts and other camera clients.
- Reconcile version/build metadata, add reproducible release tags, and distinguish source format from virtual-camera/client formats.

Acceptance: a documented setup on a second person's Mac; sustained video with Sidecar; predictable recovery; no camera imagery required in diagnostic reports.

## Gate 2 — native Mac camera, without OBS

Goal: keep the same iPad app and USB transport, replace only the final camera-output stage.

- Enroll an eligible paid Apple Developer team and configure required capabilities/profiles.
- Sign and install `iPad USB Camera Setup.app`, activate the Core Media I/O extension, and verify user approval/removal/update behavior.
- Verify source start/stop, multiple camera clients, reconnect, black fallback, bounded memory, and stable device identity in the real extension host.
- Test Teams with the native device at its advertised format, then test at least one other camera client.
- Package the USB bridge and device discovery into a user-friendly Mac companion rather than relying on separate shell commands/Homebrew at runtime.
- Offer a clear migration back to OBS while the native path is in preview. Do not run competing direct USB receivers.

Acceptance: the native camera works on a clean Mac with normal security settings, including after restart, upgrade, and uninstall. A paid membership alone is not proof of successful activation.

## Gate 3 — product and TestFlight preparation

Goal: a reviewable app experience for people who do not use Xcode.

- Select the final product name after availability/trademark checks; retain the selected Loopback graphite identity. Do not imply affiliation with Apple, Microsoft, or OBS.
- The approved iPad and Mac icons are exported and included in local builds. Complete current platform appearance variants and Store artwork checks; keep vector masters.
- Replace development-only launch instructions with onboarding, device pairing, clear permission explanations, recovery guidance, accessibility labels, keyboard support, and support links.
- Document why PiP and camera multitasking are necessary for a Mac video-call workflow. Verify that every background mode is used only for its intended supported function.
- Audit dependencies, redistribution obligations, privacy-sensitive APIs, entitlements, privacy manifests where applicable, and release versioning.
- Publish a reviewed privacy policy and support page. Confirm App Store privacy answers against the shipping binary, including any future diagnostics or analytics.
- Use TestFlight for the iPad app once membership/signing are configured. Provide testers with a compatible Mac companion and explicit hardware requirements.
- Gather installation, pairing, PiP, and camera-output feedback before wider distribution.

Acceptance: a tester can install without Xcode and complete the intended Sidecar meeting workflow with the companion; all third-party notices and privacy disclosures match what ships.

## Gate 4 — App Store review and Mac distribution

Goal: submit an iPad app and a viable Mac companion distribution route. **Store acceptance is not yet established.**

The [USB sandbox assessment](docs/guide/mac-app-store-assessment.md) found that the current usbmuxd connection is denied by App Sandbox, including with USB/network entitlements. Prefer a signed, notarized direct Mac download; keep Mac App Store distribution gated on an Apple-supported transport and a successful sandboxed end-to-end test.

- Resolve the Mac companion's sandbox and USB transport story before choosing a final channel. Access to the usbmux service, bundled helpers, and extension installation must be validated against the chosen distribution requirements.
- Evaluate **Mac App Store** distribution for the companion and camera extension. If the required USB/helper behavior cannot fit the supported sandbox/review model, use a signed, notarized Mac download alongside the iPad App Store app and explain that dependency clearly. Do not promise both apps in the Store before this is proven.
- Prepare App Store Connect records, screenshots without personal meeting content, accurate descriptions, age ratings, support/privacy URLs, signing/export-compliance answers, and review notes.
- Give reviewers a complete way to exercise the hardware-dependent iPad/Mac workflow, including the companion and any required demonstration material. Explain the visible PiP requirement and the lack of an iPad Teams dependency.
- Test distribution-signed builds on clean devices, archive reproducibly, and verify upgrades, consent behavior, and expired/removed installations.
- Submit, respond to review findings, and revise the implementation or distribution route where necessary.

Apple's [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) govern background-mode use and privacy disclosures. Apple's [camera-extension documentation](https://developer.apple.com/documentation/coremediaio/creating-a-camera-extension-with-core-media-i-o) describes packaging through an app, including Store distribution; it does not establish that this project's current USB helper or app experience is Store-ready.

## After the first supported release

Evaluate automatic device selection, additional orientations/cameras, quality/latency controls, and other video apps based on user needs and measurements. Microphone transport is a separate feature requiring explicit consent, synchronization, routing, and echo handling. Network transport would require its own security design; the current loopback/USB boundary should not be casually widened.

## GitHub binaries and Store submissions

The planned first downloadable Mac preview should be Developer ID signed and notarized, published with checksums, a dependency list, and clear architecture/OS requirements. The current ad hoc signed local build is not that release. OBS and the USB helper remain separate prerequisites until packaging and licensing are resolved. Keep source setup supported in the meantime.

A free-account iPad development build is provisioned for its owner’s device; publishing that IPA does not give other users a generally installable app. Continue owner-signed Xcode setup now, then use TestFlight for beta distribution after program enrollment.

The iPad App Store app and a Mac App Store companion would require platform-specific builds and review. They can share a product identity through universal purchase if appropriate, but one platform’s approval does not approve the other. A Mac App Store release is optional: an iPad Store app plus a Developer ID signed, notarized Mac download is also a distribution path to evaluate. The Mac App Store requires App Sandbox; validate the USB/helper architecture before committing to that channel.

References: [Apple distribution methods](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases), [Mac distribution options](https://developer.apple.com/macos/distribution), and [distribution preparation and sandbox requirements](https://developer.apple.com/documentation/xcode/preparing-your-app-for-distribution).
