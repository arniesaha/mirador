# Review access, build, and screenshot preparation

Refreshed 2026-12-16. This is a local preparation plan, not an Apple edit, upload,
submission, public host, release, or approval claim.

## App Review access

Mirador has no standalone demo. A real session needs a Mac, address, port, and token;
the companion captures a real screen and accepts real input after Screen Recording
and Accessibility grants. The safe, source-backed path is in
[COMPANION-SETUP.md](COMPANION-SETUP.md): the reviewer sets up a Mac they control.

Suggested Review Notes are included there and expressly avoid a developer desktop,
public port, or secret. The owner must enter a real review contact in App Store
Connect and confirm Apple's acceptance of this self-hosted path. If Apple needs
different access, that requires an owner decision; do not add a fake session/demo.

## Public build disposition

| Fact | Required disposition |
| --- | --- |
| `0.1.0 (2)` is verified Internal TestFlight. | Preserve it; it is not a public-submission candidate. |
| Public version `1.0` exists as a draft. | The version can be supplied as `MARKETING_VERSION=1.0` for a local archive. |
| Existing `1.0 (3)` predates the setup link. | Do not reuse or re-upload build 3. After reviewed merge and CI, refresh Apple build inventory and prepare a new public/TestFlight candidate with an unused number. |
| Existing `export` is internal-only. | Keep it unchanged; use explicit `public-export` only for a signed, owner-authorized public candidate. |
| A generic-device Release archive can be unsigned. | It proves compilation only. The export guard refuses it. |

## Screenshot candidates

Apple accepts iPhone and 13-inch iPad wells only at its current specified dimensions;
the owner must make the final upload-time check. This preparation captures the actual
candidate's empty setup screen on clean iPhone and 13-inch iPad simulators, with no
host, token, chat, or desktop content. Those are truthful setup candidates, not a
claim that a connected remote session was demonstrated.

| Candidate | Provenance | Status / owner action |
| --- | --- | --- |
| iPhone setup | Current source built for a clean iPhone simulator with `MARKETING_VERSION=1.0`. | Candidate only; visual review before any upload. |
| 13-inch iPad setup | Same build on a clean 13-inch iPad simulator. | Candidate only; visual review before any upload. |
| Connected session | No isolated demo Mac was used. | Pending a safe reviewer-controlled Mac and sanitized screen content. |
| `assets/screenshot-ipad.png` | Earlier asset with undocumented exact-build/device provenance. | Do not use for this release without owner provenance review. |

For any later connected capture: use a non-personal, non-work Mac; show no token,
private address, chats, or desktop; use a harmless input; and preserve visible app
chrome. Never change owner-host settings or TCC merely to make a screenshot.

## Owner checklist before a submission

1. Confirm the signed 1.0 archive, its build number, privacy manifest, and export
   answers against the actual binary.
2. Publish and verify the product, [setup](https://arniesaha.github.io/mirador/setup.html),
   support and privacy HTTPS URLs. The Pages workflow is manual.
3. Save truthful en-CA metadata, category (Utilities is only a candidate), age-rating
   answers, copyright, review contact/notes, price, territories, agreements, and any
   trader/legal attributes.
4. Select only the eligible public build, upload reviewed screenshots, and make the
   release setting decision in Apple UI.

The concrete blocker left after this implementation is App Review's acceptance of a
reviewer-installed companion needing macOS permissions, plus a sanctioned connected
session capture. No repository-only change can truthfully close that gap.
