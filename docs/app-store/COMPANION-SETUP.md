# Companion setup and App Review notes

Follow [Set up your Mac](https://arniesaha.github.io/mirador/setup.html) for the full
source build, signing, permissions, connection and removal steps. Verify the public
URL against the [guide source](site/setup.html) before sharing these review notes.

## Reviewer-controlled Mac

1. Use a Mac running macOS 15 or later in a logged-in graphical session. Clone
   [Mirador](https://github.com/arniesaha/mirador) to a stable path and inspect both scripts.
2. In the repository root, run `./scripts/setup-signing-identity.sh` once, then
   `./scripts/install-launchagent.sh install`. The installer builds the local host,
   creates a local token at `~/.mirador-token`, and installs the per-user service.
3. Grant Screen Recording and Accessibility to the built Mirador binary in System
   Settings when macOS asks. Do not use an ad-hoc rebuild after granting permissions:
   the installer warns that it loses those grants.
4. On the iPhone/iPad, add a profile with that Mac's LAN/private-VPN address, port
   `8787`, and the locally read token. Keep the token out of screenshots and notes.
5. To stop or remove the local companion, use `scripts/uninstall-launchagent.sh` on
   that reviewer-controlled Mac.

The companion is a source-built local service, not a polished signed/notarized
installer artifact. A release artifact should be produced only after its signing,
notarization, provenance, and support plan are actually established.

## Proposed App Review note — not saved

```text
Mirador mirrors and controls a desktop authorized by the user. The developer
provides no content catalog, demo account or remote Mac. Use a Mac you control.
Tap “Set up your Mac” on the Macs screen or in Add Mac, or visit
https://arniesaha.github.io/mirador/setup.html

Build the companion from source on macOS 15+ and grant Screen Recording and
Accessibility. While logged in, use Add Mac on iPhone or iPad to enter a name,
the Mac’s LAN or private VPN address, port 8787 and the locally generated token.
Save and connect. There is no public relay. Keep the token private and never
expose port 8787 to the public internet.
```

The owner must add an actual review contact in App Store Connect. Do not insert a
personal email, phone number, or owner-machine credentials from this repository.

## Remaining reviewer-access gap

Apple must accept a reviewer self-hosting a macOS companion that needs Screen
Recording and Accessibility. This repository cannot give the reviewer a preconfigured
Mac, create an Apple-approved demo, or safely expose an owner desktop. The owner must
resolve that acceptance path (and provide any required physical-device video) before
submission.
