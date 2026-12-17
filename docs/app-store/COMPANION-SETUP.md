# Companion setup and App Review notes

This is the shortest source-backed setup path for a reviewer-controlled Mac. It does
not create a signed/notarized companion download, an in-app demo, a public port, or
access to an owner machine.

## Reviewer-controlled Mac

1. Use a Mac running macOS 15 or later in a logged-in graphical session. Clone or
   download this repository on that Mac.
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
Mirador is a companion viewer for a Mac the reviewer controls. It has no demo
account and does not connect to the developer's machines. To test the core session,
on a macOS 15+ Mac clone/download the companion source, run the documented local
installer, grant Screen Recording and Accessibility, then enter that Mac's LAN or
private-VPN address, port 8787, and locally generated token in Mirador. The app
connects directly to that Mac; it has no public relay. Please do not expose port 8787
to the public internet or include the token in Review Notes.
```

The owner must add an actual review contact in App Store Connect. Do not insert a
personal email, phone number, or owner-machine credentials from this repository.

## Remaining reviewer-access gap

Apple must accept a reviewer self-hosting a macOS companion that needs Screen
Recording and Accessibility. This repository cannot give the reviewer a preconfigured
Mac, create an Apple-approved demo, or safely expose an owner desktop. The owner must
resolve that acceptance path (and provide any required physical-device video) before
submission.
