# TestFlight and public App Store build preparation

This is a local build/export preparation path, not a public App Store release,
upload, submission, or approval pipeline.
The client is universal iPhone/iPad, requires iOS/iPadOS 26, and currently uses
`com.mirador.client`. Confirm that identifier is available in the intended Apple
Developer account before registering it or creating the App Store Connect record.

## Build

With Xcode and XcodeGen installed on a Mac:

```sh
cd clients/Mirador
./scripts/testflight-build.sh unsigned   # generic iOS Release archive, no signing
```

Version defaults come from `project.yml`: **0.1.0 (1)**. Info.plist resolves those
build settings; never edit a second hard-coded version there. The owner-supplied
Dec 16 inventory says TestFlight **0.1.0 (2)** is already verified for Internal
Testing. Preserve it: this repository cannot choose or upload another build number.

Once the intended team, App ID, App Store Connect app record, Apple Distribution
certificate/private key and matching provisioning profile are ready:

```sh
export DEVELOPMENT_TEAM=YOUR_CONFIRMED_TEAM_ID
export BUILD_NUMBER=UNUSED_NUMBER_FROM_OWNER_INVENTORY
./scripts/testflight-build.sh archive
./scripts/testflight-build.sh export
```

Outputs default to `build/testflight/` (gitignored); `BUILD_ROOT` may override it.
Archive mode uses existing signing assets and deliberately does not opt into automatic
Apple account/provisioning writes. Configure those in Xcode first if needed.
`export` refuses an unsigned archive, exports an IPA locally using
`app-store-connect`, and deliberately marks the export **internal TestFlight testing
only**. It remains the default export mode.
It does not upload or alter tester groups. Use Xcode Organizer / Apple's supported
Transporter flow for the separately authorized upload; then wait for processing and
add the build to an internal group containing the intended App Store Connect users.
For an explicitly prepared public candidate, first have the owner reconcile App Store
Connect inventory and then use the same signed archive with an intentional command:

```sh
export DEVELOPMENT_TEAM=DK2PC4RH5G      # supplied team; owner reconfirms before use
export MARKETING_VERSION=1.0             # public draft version, not an upload
# BUILD_NUMBER stays unset until the owner selects an unused inventory value.
./scripts/testflight-build.sh archive
./scripts/testflight-build.sh public-export
```

`public-export` has the same signed-archive guard but omits the internal-only export
restriction. It creates a local export only; it does not upload, select a build,
change App Store Connect, invite testers, submit, or release. External testing,
Beta App Review, App Review, and public App Store submission remain owner actions.
No team IDs, credentials, certificates or profiles belong in this repo.

## Privacy and validation

`Sources/PrivacyInfo.xcprivacy` declares UserDefaults reason **CA92.1**: the app
reads/writes its own non-secret saved Mac metadata and selected profile
(`HostProfiles.swift`). System Boot Time reason **35F9.1** covers the local
`ProcessInfo.systemUptime` deadlines used for connection, capture and heartbeat
timers (`RemoteSession.swift`); boot timestamps are not transmitted or persisted.
Credentials use Keychain. No tracking/analytics SDKs are included; screen
and input traffic goes directly between the user's device and selected Mac, not
to a developer backend. Reaudit this declaration if telemetry, SDKs or APIs change.
The manifest is bundled by the existing Sources resource discovery.

Do not infer a successful beta installation or UI acceptance from an unsigned archive.
Before inviting testers, verify the uploaded version/build, privacy manifest,
encryption/export-compliance answer for the actual shipped binary, local-network
permission, pairing, screen streaming, input, saved-profile credential isolation and
safe Mac switching on the target iPhone and iPad. The client still permits plain
WebSockets for LAN/Tailscale; that pre-existing security behavior is unchanged here.

The hosted simulator readiness failure remains separate from this local archive
preparation. This document does not waive required CI or repair historical merge
protection divergence. Preserve the normal reviewed PR / exact-head checks route.
