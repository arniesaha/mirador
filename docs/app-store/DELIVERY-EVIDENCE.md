# Delivery evidence — 2026-12-16

## Outcome requested

Prepare Mirador for a future TestFlight-to-public-App-Store path through Drover while
preserving verified Internal TestFlight `0.1.0 (2)`. No Apple UI, upload, submission,
release, certificate, remote host, or public Pages deployment was performed.

## Session and source

- Worker: `harness-5dad80a5-4dbf-4e9d-a531-bb123e7ba1bd`.
- Base: `origin/main` `29b3e13865404664f91a0b112a254c195792d8ab` on
  `release/app-store-20261216`.
- Harness receipt: worktree read/write/exec passed; Git 2.54.0, Xcode 27.0, Swift
  6.4, and XcodeGen 2.46.0 were available.
- Prior App Store packet was carried forward with a cherry-pick that preserves its
  original author and source commit `b809e856c4253708d6a12104af6bebce6c125104`.

## Work completed locally

- Added `public-export`, an explicit local export option that omits the internal-only
  restriction; existing `export` remains internal-only. Both require a signed archive.
  `MARKETING_VERSION=1.0` remains an override; no build number was selected.
- Confirmed the privacy manifest carries `CA92.1` (UserDefaults) and `35F9.1`
  (System Boot Time). No telemetry or relay was added.
- Added tracked product, support, and privacy-page source plus a manual-only Pages
  workflow. The public issue tracker is the stated public support path; no unrelated
  personal contact information was added.
- Added exact companion/reviewer setup and source-backed proposed Review Notes.
  The companion remains source-built, not represented as signed or notarized.
- Refreshed en-CA listing, disclosure, review, export, category, age-rating, and
  owner-decision distinctions. Nothing was saved in Apple systems.

## Validation and artifacts

| Check | Result / path |
| --- | --- |
| Export guard test | Passed: `python3 clients/Mirador/scripts/test-release-preparation.py`; rejects a missing archive and an archive containing an unsigned `.app`, preserves `testFlightInternalTestingOnly` for `export`, omits it for `public-export`, and replaces `xcodebuild` with a no-op. It creates no IPA and contacts no Apple service. |
| Manifest validation | Passed: `plutil -lint clients/Mirador/Sources/PrivacyInfo.xcprivacy`. |
| Generic Release archive | Passed unsigned at `clients/Mirador/build/app-store-20261216/Mirador.xcarchive`, with `MARKETING_VERSION=1.0`. It is compilation evidence only and cannot be exported. |
| macOS host tests | Passed: `swift test`, 99 Swift Testing tests. |
| Historical iPhone test | An earlier `MiradorInputTests` run on the iPhone 18 Pro produced 17/24 passing and 7 secondary-click failures. `InputCaptureViewTests.makePadView` deliberately asserts the iPad idiom, so that was the wrong destination, not release-failure evidence. Historical result: `clients/Mirador/build/app-store-20261216-tests/Logs/Test/Test-MiradorInputTests-2026.12.16_18-43-54--0700.xcresult`. |
| Correct iPad test | Passed: `xcodebuild -project clients/Mirador/Mirador.xcodeproj -scheme MiradorInputTests -destination 'id=78D64728-CF11-4C29-A111-1B9717F97765' -derivedDataPath "$PWD/clients/Mirador/build/app-store-20261216-tests-ipad" test`; 24/24 tests on the booted 13-inch iPad Pro (M5) simulator. Result: `clients/Mirador/build/app-store-20261216-tests-ipad/Logs/Test/Test-MiradorInputTests-2026.12.16_20-03-10--0700.xcresult`. |
| iPhone candidate | `artifacts/mirador-1.0-iphone-18-pro-setup.png`, actual clean setup state, 1206×2622, simulator build with `MARKETING_VERSION=1.0`. |
| iPad candidate | `artifacts/mirador-1.0-ipad-pro-13-m5-setup.png`, actual clean setup state, 2064×2752, same build. |

The two images contain no profile, token, private address, chat, or desktop. They are
truthful disconnected/setup candidates, not connected-session evidence; parent visual
review is required before any Apple upload.

## Verified result versus remaining owner action

Verified: local 1.0 source compiles as an unsigned generic-device archive; safe
simulator setup candidates exist; the intended iPad input suite passes 24/24; a
public-export option is available but guarded; the existing Internal TestFlight build
was untouched.

Pending: owner reconciles live Apple inventory and selects an eligible signed build,
publishes/verifies HTTPS support/privacy URLs, resolves App Review acceptance of the
reviewer-installed Mac companion (not established by this source-built path), obtains
a safe connected-session capture, completes Apple privacy/export/age/category/pricing/
territory/trader/legal/review-contact forms, and performs any authorized Apple
upload/submission/release. Do not claim public release or Apple approval.
