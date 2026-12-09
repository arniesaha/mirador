# Native Mirador client — additional agent instructions

Read the repository root `AGENTS.md` first. These instructions apply to this subtree.

## Project and connection model

- `project.yml` is the source of truth. Run `xcodegen generate` after source/target
  changes; do not commit generated `.xcodeproj`, build directories or archives.
- Keep the app universal (iPhone and iPad), minimum iOS/iPadOS 26, bundle identifier
  `com.mirador.client`. Do not change team/bundle identity casually.
- Saved Mac metadata is in UserDefaults; each profile's token belongs in Keychain.
  Preserve stable profile IDs, credential isolation, migration recovery and retry.
  Do not put tokens back into UserDefaults, diagnostics or screenshots.
- There is one active remote session. Switching/disconnecting must stop the prior
  video/input sockets, metrics work and reconnects. Preserve the connection epoch
  fence so stale callbacks cannot revive or mutate an old session.
- Keep touch, pointer/secondary click, keyboard/modifiers and scroll behavior working
  across iPhone/iPad layouts and letterboxed stream geometry.
- Maintain LAN/Tailscale compatibility. Read the ATS comment in `project.yml` before
  changing transport keys; adding `NSAllowsLocalNetworking` can break the existing
  arbitrary-load exception used for Tailscale addresses. Do not expand exceptions
  or replace the transport/security model without addressing host compatibility.

## Build and test

From this directory, on a Mac with Xcode supporting the deployment target:

```sh
xcodegen generate
xcodebuild -project Mirador.xcodeproj -scheme Mirador -showdestinations
```

Use a concrete eligible UDID, not a guessed model name or the first `simctl` device.
Use `.github/workflows/ci.yml` for runtime provisioning/selection and bounded
readiness diagnostics, especially on Intel runners. Example commands (replace UDIDs):

```sh
xcodebuild -project Mirador.xcodeproj -scheme Mirador \
  -destination 'platform=iOS Simulator,id=<eligible-iPad-UDID>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Mirador.xcodeproj -scheme MiradorInputTests \
  -destination 'platform=iOS Simulator,id=<eligible-iPad-UDID>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO test
xcodebuild -project Mirador.xcodeproj -scheme MiradorUITests \
  -destination 'platform=iOS Simulator,id=<eligible-device-UDID>' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO test
```

Run saved-Macs UI journeys on both an eligible iPhone and iPad when changing those
flows. Preserve add/edit/delete/relaunch/retry/disconnect/switch coverage and fixture
isolation. Do not drop a device journey or hide a tap/hit-testing failure to get green.
A simulator build/fixture does not prove production Keychain behavior, ScreenCaptureKit
streaming, live input or physical two-Mac switching; verify or label each gap.

## Privacy and distribution

Follow `TESTFLIGHT.md`. Marketing/build versions come from build settings, not a
second hard-coded Info.plist value. Build 0.1.0 (1) is already used; future uploads
need a verified unused build number. Do not rebuild/reupload the used version as a
way to diagnose a connection issue.

Keep `PrivacyInfo.xcprivacy` bundled. Its UserDefaults reason is CA92.1; re-audit
required-reason APIs, SDKs and collection declarations when changing behavior.
Encryption/export declarations must match the actual binary, not a guessed default.
Archive/export is not upload; unsigned archive success is not install acceptance.
Keep Apple credentials/certificates/profiles outside the repository, retain existing
keychain state, and preserve internal-only export when internal testing is requested.
