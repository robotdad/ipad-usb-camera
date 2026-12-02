# Privacy: current source-build prototype

Last updated: December 2, 2026.

This describes this repository's camera apps and local bridge. It must be reviewed against the shipping binaries before any App Store submission; it is not a claim about future features or third-party applications.

## Camera video

The iPad app captures video only after camera permission and starting the camera. It transfers JPEG frames to the user's Mac over the USB bridge. The app and Mac bridge use loopback listeners; they do not expose a LAN camera service or upload camera frames to a project cloud service.

The camera apps and relay do not save photographs or video recordings. The current implementation does not capture the microphone. PiP keeps the camera visible while using another app; iPadOS can pause it when the tile is stashed or the device locks.

## Accounts, analytics, and diagnostics

The camera software has no project account system, advertising, tracking, or analytics service. Apple Account sign-in is for Xcode/development signing, not a project account. Development tools and the operating system may create their own logs. Local status/health data includes connection state, frame counts/freshness, and client counts.

When reporting a problem, share redacted version and status information rather than device/account identifiers, meeting screenshots, or camera recordings.

## OBS, Teams, and Sidecar

OBS receives video from the local relay. Teams receives OBS's virtual-camera output, and may transmit it to a meeting when you enable video. OBS and Teams can record or transmit according to their settings and your actions. Their own privacy terms and your organization's policies govern those actions. Sidecar and development signing are Apple features with their own requirements.

## Website and support

The GitHub Pages site uses local assets and no project analytics or remote font service. GitHub hosts the site and repository and handles web requests under its own [privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Public issues are public: do not include sensitive diagnostics or camera content.

Contact the maintainer through [the repository](https://github.com/robotdad/ipad-usb-camera) for project questions. Before a Store release, finalize support contact details, review required disclosures, and update this policy for any changed behavior.
