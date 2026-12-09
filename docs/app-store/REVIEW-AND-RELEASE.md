# Review access, public-build, asset, and Dec 9 plan

Prepared 2026-12-08. This is a bounded preparation plan. It does not authorize a
build upload, Apple edit, test distribution, public host, release, or submission.

## App Review access: the real blocker

The app has no standalone or bundled demo. On first use it exposes “Add Mac”, and a
usable session needs a host, port, and token. The macOS companion captures a real
screen and accepts real input after Screen Recording and Accessibility grants. There
is no source-supported way for a reviewer to exercise the core session without a Mac
they can configure and a valid token.

Apple’s review guidance requires full access, and says apps with required hardware
must provide a video showing the app pairing/interacting with that hardware on a
physical Apple device. Its Review Information reference also calls for a contact and,
when sign-in is required, non-expiring demo credentials. See [App Review Guidelines
2.1](https://developer.apple.com/app-store/review/guidelines/), [complete review
information](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/),
and [platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
(retrieved 2026-12-08).

### Minimal self-hosted review path to evaluate

This is an evaluation, not a guarantee that App Review will accept it:

1. Provide a downloadable Mac companion from the public repository/release source
   and an accurate, short setup guide: macOS 15+, clone/download, local signing
   identity, install command, local token, Screen Recording, Accessibility, then
   add that Mac in Mirador.
2. Give Review Notes a small physical-device video that shows the iOS app connecting
   to a separately configured Mac and exercising screen/video plus a harmless input
   action. Describe the companion, each required grant, LAN/private-VPN scope, and
   how the reviewer obtains the token locally. Do not include a real token in notes
   or video.
3. Make the reviewer use a Mac under their own control; do not ask them to reach the
   owner’s personal Tailnet, work machine, or a publicly exposed port 8787.
4. Supply actual owner contact details in the form and a concise troubleshooting/
   disconnect path. Do not fill the currently empty fields with invented details.

**Precise remaining blocker:** source provides a self-built host install flow, not a
reviewer-ready companion binary or a standalone iOS demonstration. It also cannot
prove Apple reviewers can obtain the Mac, grant permissions, or complete the setup.
The smallest follow-on decision is for the owner to validate this self-hosted path
with App Review guidance/appointment before submission. If it is not accepted, a
separate, fully functional in-app demo mode would need prior Apple approval under
Guideline 2.1; do not implement a fake screen or expose a remote-control service.

## Public version/build disposition

| Fact | Disposition |
| --- | --- |
| Observed public App Store version is `1.0`, with no selected build. | A compatible build must be deliberately produced/selected for 1.0 only after fresh inventory. |
| Source settings default to `0.1.0 (1)`. | This differs from the public-version draft; do not assume any mapping or reuse. |
| Accepted TestFlight `0.1.0 (1)` is reported internal-only and works owner iPhone → Studio. | Preserve it as internal evidence only; it is not public-eligibility or App Review proof. |
| `TESTFLIGHT.md` says `0.1.0 (1)` is used and future uploads need a verified unused build number. | Do not guess an unused number, rebuild/upload the used build, or change the internal-only default. |
| `testflight-build.sh export` writes automatic-signing export options. | Do not claim the helper recreated the accepted upload: the reported accepted build used dedicated manual signing. |

Required separate public-export path:

1. Owner obtains a fresh, all-status App Store Connect build inventory for
   `com.mirador.client`, including marketing version, build number, processing state,
   TestFlight/internal status, and public eligibility.
2. Owner chooses the 1.0 version/build relation and an unused build number from that
   inventory; signs/archives with the intended distribution assets; validates the
   resulting exact binary and export compliance.
3. Only with explicit later authorization, upload/select that public build, attach
   complete metadata/review information, and take the owner’s release decision.

This packet makes no number claim, no upload, and no change to internal testing.

## Screenshot and banner matrix

Apple currently requires at least one screenshot and accepts at most ten per device
size; images must be JPEG/JPG/PNG without alpha. For an app supporting iPad, at least
one 13-inch iPad screenshot is required; for iPhone, at least one Dynamic Island
(medium) screenshot is required. Apple may scale highest-resolution screenshots only
when the UI is consistent. Use the current device wells at upload time, because the
accepted matrix evolves. Sources: [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications),
[upload app previews and screenshots](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/),
and [manage App Store assets](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-your-app-store-assets)
(retrieved 2026-12-08).

| Placement / source | Current status | Use / crop direction | Gate |
| --- | --- | --- | --- |
| iPhone Dynamic Island (medium) screenshot | Missing | Capture the real “Saved Macs” setup screen (no host/token) and an active, redacted remote screen. Keep actual app chrome visible. | Required; capture an accepted current Apple size (the current reference includes 1179×2556 and 1206×2622 variants). |
| iPad 13-inch screenshot | Missing | Capture landscape remote view with safe Mac content; show enough app chrome to make the viewing/control context clear. | Required because the target is universal. Capture one currently accepted 13-inch size (the reference currently lists 2064×2752/2752×2064 and 2048×2732/2732×2048 variants). |
| Existing `assets/screenshot-ipad.png` | 1668×2420 (iPad 11-inch listed size) | Possible composition reference only. It has broad black top/bottom framing, a visible “h264 6ms” indicator, and a scenic Mac desktop. Do not use its `6ms` text as a performance claim. | Re-capture/verify against the exact public build, accepted well, clean test content, and content rights before considering upload. It does not satisfy the required 13-inch capture by itself. |
| Existing app icon | 1024×1024 repository asset | Retain as-is during this preparation. | Owner confirms rights and final App Store icon compliance; no overwrite. |
| Existing logo | 512×512 repository asset | Arch/mountain motif can anchor supporting artwork, with safe margins and no imitation device UI. | Owner confirms provenance; it is not a replacement for screenshots. |
| Pending Codex banner concept A/B | Parent-generated, pending input | Reserve as “concept A/B — artwork, not device screenshot.” If a permitted creative/header placement is later chosen, crop only after its exact well/specification is confirmed. | Do not upload or represent as app UI. No exact banner dimensions are asserted here because the placement has not been selected/queried. |

Suggested screenshot captions, tied to actual UI rather than slogans:

1. “Add the Mac you want to reach” — Saved Macs / Add Mac flow with all identifiers
   and tokens removed.
2. “View your Mac from iPhone or iPad” — connected screen with non-sensitive demo
   content and visible Disconnect control.
3. “Use touch, keyboard, and trackpad input” — only if the exact gesture/UI is shown
   in the public build, without an unverified response-time figure.
4. “Keep separate Macs in separate profiles” — only after the physical test verifies
   profile/token isolation without exposing either token.

Generated artwork is not a substitute for screenshots. Apple says screenshots must
accurately represent the app experience, and its asset guidance distinguishes creative
artwork from in-use screenshots. The two pending images are deliberately not waited
on or generated again in this cohort.

## Dec 9 fresh-Mac acceptance run

Use a freshly prepared second Mac and a real iPhone/iPad. Keep each Mac’s checkout on
disk, token separate, and signing/permission state untouched except for legitimate
local setup. Never copy Studio’s token/keychain, reset TCC, revoke certificates, or
expose port 8787 publicly.

| Step | Acceptance evidence | Stop / record condition |
| --- | --- | --- |
| 1. Fresh-host setup | Follow `docs/mac-host-setup.md`: macOS 15+, local checkout, local signing identity, documented installer, default display unless explicitly configured. | Any missing macOS grant, managed-device restriction, or installer failure. Do not work around it. |
| 2. Credential isolation | Confirm a new local token exists only for the second Mac; add a distinct phone profile. Do not print or screenshot either token. | Token appears copied from Studio or into logs/screenshots. Stop and remediate locally. |
| 3. Video and input | From the phone, connect to second Mac on LAN/private VPN; verify visible video plus one authorized harmless pointer/keyboard action, then disconnect. | Missing Screen Recording/Accessibility, failed auth, or unsafe target. Record sanitized symptom. |
| 4. Studio → second Mac → Studio | Start on Studio, disconnect/switch to second Mac, exercise video/input, then switch back. Confirm only one active session and the correct saved profile each time. | Prior session continues, stale video/input returns, or profile credentials cross. |
| 5. Relaunch | Force-close/relaunch the app; confirm profile metadata persists and tokens remain usable only for the correct profiles. | Profile loss, Keychain error, or cross-profile credential behavior. |
| 6. Offline host | Attempt the second profile while it is deliberately offline, then confirm an actionable failed state and reachable Disconnect/saved-Macs path. | UI traps the user, reconnects unexpectedly, or shows sensitive information. |
| 7. Wrong token | Use a throwaway/wrong token for the second host and verify failure without revealing the token; restore only the correct local token afterwards. | Connection succeeds unexpectedly or credential is exposed. |

The source tests cover profile credential isolation, session handoff, and an offline
navigation fixture. They do **not** prove physical Mac permissions, actual capture,
input injection, private-network routing, App Review access, or public-build behavior.

## Morning owner summary

True blockers for any later public submission:

1. No public privacy-policy/support-contact page; privacy answers and policy are not
   queried/saved in the supplied state.
2. No reviewer-access solution proven for the required self-hosted Mac companion;
   no standalone demo exists.
3. Version `1.0` has no selected build; `0.1.0 (1)` is internal-only and does not
   establish a public build/version path.
4. Required iPhone and 13-inch iPad screenshots are missing; the existing 11-inch
   image needs re-verification and source/content-rights confirmation.
5. Dec 9 physical two-Mac/video/input/relaunch/offline/wrong-token evidence is still
   pending.

Owner-only decisions still needed: truthful App Review contact details and review
notes; privacy policy/answers; category and age-rating questionnaire; pricing,
territories, agreements and trader/legal attributes if applicable; final public
build/version/signing/export answers; support/marketing URLs; screenshot selection;
and release setting. None requires a platform redesign tonight.
