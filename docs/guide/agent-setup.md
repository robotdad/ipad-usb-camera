# Set up with an agent

You can give a Mac-capable coding agent this brief after cloning the repository. It is a setup request, not permission to join calls, send messages, publish recordings, change account security, or enter your credentials for you.

> Read AGENTS.md and docs/guide/setup.md. Set up this checkout to use my iPad camera over USB in Teams through the already-installed OBS virtual camera. Inspect the development tools and discover my attached iPad; do not reuse another person's paths, identifiers, or signing team. Use my free Personal Team for the iPad app. Preserve existing OBS collections. Prepare the builds and configuration before asking me to handle any necessary signing, trust, Developer Mode, camera, or extension approval. Bundle those instructions clearly and locate the actual UI on my macOS version. Verify each stage independently: physical USB source frames, live Mac preview, OBS input, running virtual camera, and settled moving video in Teams. Then verify PiP while Sidecar is foregrounded. Keep the tile visible. Don't claim success from a dropdown label, cached previous-camera frame, or an OBS output clock. Record versions, measured incoming fps, and any remaining limits without saving camera imagery. Keep the native-camera migration path intact.

## What you will still need to do

An agent can prepare source, build, configure the local bridge, and inspect app states. You handle Apple Account sign-in/agreements, passwords/keychain prompts, physical iPad Developer Mode restart confirmation, development-profile trust, camera permission, and security-sensitive macOS approvals.

The codesign prompt is a Mac dialog and normally takes your Mac login/keychain password. If Sidecar places it somewhere unreachable, disconnect the iPad display temporarily from the Mac's Screen Mirroring controls. Do not confuse this with the iPad's own security settings.

## A useful handback

Ask your agent to report:

- Checkout, commit, device model, iPadOS/macOS/Xcode/OBS versions.
- Whether each pipeline stage was verified and how.
- Actual incoming camera fps and source dimensions.
- Whether PiP stays active with Sidecar and whether landscape orientation is correct.
- Whether Teams stays live after its camera-switch transition settles.
- What remains open/running, and the command to resume later.

No account identifiers, device serial numbers, camera recordings, or passwords are needed in a public issue.
