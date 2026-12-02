# Contributing

Start with [AGENTS.md](AGENTS.md), [development](docs/guide/development.md), and [architecture](docs/guide/architecture.md). Contributions from people working with agents are welcome; the same verification standards apply.

## Issues

Identify the first failing stage: iPad capture, PiP/Sidecar, USB bridge, Mac preview, OBS relay, virtual camera, or Teams. Include relevant app/OS/tool versions and device model, source freshness/fps, and redacted errors. Camera video, chat screenshots, account identifiers, UDIDs, serials, and credentials are not required.

For a privacy or security-sensitive report, do not post exploit details or personal data publicly. Contact the maintainer through the GitHub profile's available contact options; a dedicated private reporting process is a release-readiness item.

## Changes

Explain the problem, intended behavior, and how the result was verified. Keep scope focused. Preserve local signing and existing OBS settings. Include relevant automated checks and identify hardware checks that were or were not possible. Do not represent a simulator/unsigned build as physical camera or signing verification.

For capture changes, check PiP, orientation, Sidecar, and interruption/resume. For transport changes, check framing, backpressure, disconnect/reconnect, and stale-output behavior. For camera-output changes, inspect actual output in a camera client and settled Teams video.

Do not add recordings, analytics, cloud services, microphone access, network listeners beyond loopback, or security bypasses as incidental changes. Those need an explicit feature/design discussion.

## License and artwork

Project code and original vector concepts are MIT licensed. Dependencies keep their own licenses. Contributions are accepted under the project's MIT license unless agreed otherwise. Do not introduce third-party logos or artwork without appropriate rights.
