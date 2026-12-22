# Disclosure, provenance, and Apple-form preparation

Refreshed 2026-12-16. This document is source-grounded preparation, not legal advice,
an export classification, a rights clearance, or a saved App Store Connect response.

## Apple readback coverage

| Area | Present / absent / denied / not queried | What is actually known |
| --- | --- | --- |
| iOS app/version | Owner-supplied current inventory | App `6844787313`, bundle ID `com.mirador.client`; public `1.0` is a draft. |
| Existing build | Owner-supplied current inventory | `0.1.0 (2)` is verified Internal TestFlight only; do not re-upload it. |
| Selected public build | Not supplied | No candidate is selected for version 1.0. |
| en-CA listing, screenshots, review notes | Proposed in repository | Not saved in App Store Connect by this work. |
| Privacy, export, age rating, category | Not queried/saved here | Owner completes Apple's current forms for the exact signed public binary. |
| Price, territories, trader/legal, agreements | Unknown | Explicit owner decisions; do not infer them. |

## Source-to-form map

| Topic | Source-grounded fact | Candidate preparation / open question |
| --- | --- | --- |
| App capability | `ContentView.swift`, `RemoteSession.swift`, `VideoClient.swift`, and `InputClient.swift` show a user-selected host/port/token, H.264 video over `/ws/video`, and JSON input over `/ws/input`. `project.yml` targets iPhone and iPad. | Describe remote screen viewing and input only after matching the exact public binary and device test. No public relay or cloud-backend capability is in scope. |
| Local networking | `project.yml` supplies `NSLocalNetworkUsageDescription`; it also deliberately sets `NSAllowsArbitraryLoads` so `ws://` works for LAN/Tailscale addresses. | App Review notes must accurately explain direct local/private-VPN connection. Owner must decide whether the final build’s transport posture is acceptable; do not call it encrypted or “secure” without evidence. |
| Credentials | `HostProfiles.swift` stores non-secret profile metadata in UserDefaults; `KeychainProfileCredentials.swift` stores tokens per profile in Keychain. Profile tests cover isolation/migration. | Privacy review must cover the final app and any integrated code, not only this source audit. The token is sensitive; do not put one in screenshots, notes, or the repository. |
| Privacy manifest | `Sources/PrivacyInfo.xcprivacy` says no tracking, no collected data types, and UserDefaults reason `CA92.1`. `Package.swift` has no package dependencies. | Candidate starting point: review whether “No, we do not collect data from this app” truthfully covers the shipped app and all partners. The developer must validate the full binary and operating practice; do not save this as an answer from source alone. |
| Host behavior | `HTTPServer.swift` authorizes requests before `/ws/video`, `/ws/input`, `/metrics`, and MJPEG routes. `CaptureCoordinator.swift` and `MiradorMain.swift` make capture demand-driven; the host dispatches real input. | This supports a sensitive-control warning, not a claim of absolute protection, zero cost, universal availability, or measured latency. |
| Host requirements | `Package.swift` declares macOS 15. [Set up your Mac](site/setup.html) covers the logged-in desktop session, companion install, Screen Recording and Accessibility. | Product copy and Review Notes must say that a separately configured Mac companion is required. |

## Privacy preparation

Apple requires a publicly accessible privacy-policy URL and App Store Connect privacy
details that include the developer’s and integrated third parties’ practices. Source
inspection is valuable evidence but not enough to publish a data-use declaration.
Apple’s instructions: [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
and [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
(both retrieved 2026-12-08).

Proposed fact inventory for the owner to validate against the final public binary and
operations:

- The app stores profile name, host, port, and selection locally in UserDefaults.
- It stores the per-host token in the device Keychain.
- It sends the selected token and screen/input traffic directly between the device and
  the user-configured Mac host. The repository contains no analytics SDK/dependency
  declaration or developer relay; that does not itself prove all collection answers.
- The app asks for local-network access. It does not declare a camera, microphone,
  photos, contacts, or location usage string in the reviewed source.

Concrete privacy gaps:

1. `site/privacy.html` is a tracked policy source, but this commit does not host it.
   Owner must publish and verify its public HTTPS URL before submission.
2. No source review can establish how a future signed release, linked services, support
   process, crash reporting, or web pages handle data. Re-audit those exact components.
3. It is unknown whether the owner will collect support requests, IP logs, or any
   reviewer telemetry outside this repository. State the actual practice in the policy.

## Export and encryption preparation

The client uses Apple frameworks including Security for Keychain queries and permits
plain `ws://`; this review found no third-party package and no explicit custom
cryptographic implementation in the examined client sources. That is **not** an export
classification and does not determine App Store Connect’s encryption answers. The
owner must answer Apple’s current questionnaire for the final signed binary, linked
libraries, destinations, and distribution plan; retain any required documentation.
See [Apple’s export-compliance overview](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/)
(retrieved 2026-12-08).

## Age rating and category preparation

Do not infer an age rating from the absence of a content SDK. Mirador displays and can
control an arbitrary screen selected by the user, so the owner must answer the current
age-rating questionnaire from the actual product and relevant controls. Nothing here
is a saved questionnaire selection. Apple’s current flow is documented at
[Set an app age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating)
(retrieved 2026-12-08).

**Candidate category for owner consideration: Utilities.** The source supports a
device-control utility framing, but does not settle category policy or customer
positioning. The owner must choose and save the category, and separately resolve any
pricing, territories, agreements, trader/legal, or regional availability attributes
that were not queried in the supplied readback.

## URLs and rights/provenance

Mirador is a general-purpose viewer for a desktop the user authorizes. The developer
provides no content catalog. This distinction does not establish rights to material
on a mirrored desktop or clear any screenshot for publication.

The support page links to `https://github.com/arniesaha/mirador/issues`, a public
project tracker. It is not a promise of private support. The owner must choose and
publish a private support contact only if their real support practice needs one; this
work does not copy personal contact details from unrelated sources.

Asset and dependency reconciliation:

| Item | Repository evidence | Known provenance / remaining concrete question |
| --- | --- | --- |
| Host/client code | `Package.swift` has no declared package dependencies; client imports Apple frameworks and SwiftUI. | Verify final archive’s linked frameworks and any later added SDKs before privacy/export answers. |
| Project license | `LICENSE` is MIT, copyright 2026 Arnab Saha. | This covers repository licensing text, not a proof that every screenshot/background or generated creative has public-release rights. |
| App icon | `clients/Mirador/Sources/Assets.xcassets/.../icon-1024.png`, 1024×1024. | Existing repository asset; original authorship/rights record is not in the repository. Owner must confirm it. Do not overwrite it for this preparation. |
| Logo | `assets/mirador-logo.png`, 512×512. | Existing repository asset; source/provenance record is not present. Owner confirmation needed before external marketing use. |
| Existing iPad image | `assets/screenshot-ipad.png`, 1668×2420. | It shows an in-use app screen, but original photo/screen-content rights and exact-public-build/device provenance are not documented. Re-capture or document them before upload. |
| Pending banners | Two Codex image-generation concepts are being prepared by the parent. | Pending input, not reviewed and not an app screenshot. Confirm usage terms/provenance and label them as artwork if used in an allowed creative placement. |

No blanket rights waiver is requested. The actionable unknowns are ownership of the
three existing graphics, the displayed Mac content/background in the iPad image, and
the final terms/provenance of the two pending generated concepts.
