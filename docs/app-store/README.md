# Mirador App Store preparation packet

Refreshed 2026-12-16 (Pacific) from the current source and owner-supplied Apple
inventory. It is local preparation, not an App Store Connect edit, upload,
submission, release, or approval claim.

## Index

- [Disclosures and form decisions](DISCLOSURES.md)
- [Review access and companion setup](REVIEW-AND-RELEASE.md)
- [Exact companion setup](COMPANION-SETUP.md)
- [Mac setup guide](site/setup.html) and [product, support and privacy pages](site/index.html).
  The owner handles publication.
- [Delivery evidence](DELIVERY-EVIDENCE.md)

## Scope and current status

| Item | Current supplied/source-grounded state | Owner action |
| --- | --- | --- |
| App record | `6844787313`, `com.mirador.client`, team `DK2PC4RH5G`; public version `1.0` is a draft. | Do not represent it as submitted, approved, or released. |
| Existing beta | TestFlight `0.1.0 (2)` is VERIFIED for Internal Testing on Dec 16 (one invite, one install, seven sessions). | Preserve; do not duplicate-upload. |
| Public build | The existing internal-only export is ineligible for public submission. | Owner reconciles Apple build inventory, chooses any new build number, signs, archives, and selects the eligible build. |
| en-CA listing | The copy below is proposed, not saved. | Owner verifies final binary and saves it in App Store Connect. |
| Pages | Tracked static source exists under `site/`; it is not hosted by this change. | Configure/approve Pages publishing and verify public HTTPS URLs. |
| Review access | No fake demo and no owner desktop are supplied. | Resolve the self-hosted reviewer setup gap in Review Notes. |

No Apple field was saved or changed while preparing this packet. “Draft” below always
means proposed text held in this repository, not content present in App Store Connect.

## en-CA listing draft — not saved

The following copy states only source-supported behavior: a universal iPhone/iPad app
connects directly to a user-configured macOS host over LAN/private VPN, shows the
host screen, and sends touch/trackpad/keyboard input. It avoids performance promises,
public-relay claims, and an absolute privacy/security guarantee.

| Field | Draft / action | Limit check |
| --- | --- | --- |
| Promotional text | Exact copy below. | 140 characters / 170 max |
| Description | Exact copy below. | 924 characters / 4,000 max |
| Keywords | Exact copy below. | 74 UTF-8 bytes / 100 max; no competitor names or repeated “Mirador”. |
| Support URL | Proposed Pages `support.html`; it links to the public issue tracker and asks users not to post tokens/private hosts. | Required; owner publishes and verifies HTTPS first. |
| Marketing URL | Proposed Pages `index.html`. | Optional; owner publishes and verifies HTTPS first. |
| Copyright | `2026 Arnab Saha` **pending owner confirmation**. | Required; matches the repository MIT copyright notice, but is not an Apple save. |

### Exact draft copy

**Promotional text**

```text
Connect to your own Mac on a local network or private VPN from iPhone or iPad. View its screen and send touch, keyboard, and trackpad input.
```

**Description**

```text
Mirador is a companion viewer for your own macOS computer. Add a Mac by entering its address, port, and separately provided token. When it connects, view its live screen and use touch, trackpad, keyboard, and scroll controls to interact with that Mac.

Use Mirador with a Mac running the Mirador host on your local network or a private VPN. The Mac host uses ScreenCaptureKit and H.264 encoding; you grant Screen Recording and Accessibility permissions on that Mac. The iPhone/iPad app connects directly to the Mac. There is no public relay.

You need:
• A Mac running macOS 15 or later
• An iPhone or iPad running iOS/iPadOS 26 or later
• The Mac host installed and configured with its own token
• A local network or approved private VPN connection

Notes:
• This app controls the Mac you configure. Treat the token and input access as sensitive.
• It requests Local Network permission when connecting to a Mac on your LAN.
```

**Keywords**

```text
remote desktop,mac control,screen viewer,LAN,private VPN,keyboard,trackpad
```

Apple currently documents 170 characters for promotional text, 4,000 characters for
description, and 100 bytes for keywords; it also requires a support URL to lead to
actual contact information. See [Apple platform-version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
(retrieved 2026-12-08).

### Draft-to-saved checklist

- [ ] Owner confirms every claim against the chosen public build and physical-device results.
- [ ] Owner publishes and verifies the static support and privacy URLs; chooses a private support contact only if one is required by their operating practice.
- [ ] Owner publishes a public privacy-policy URL and completes the privacy questionnaire from the final app/data flow.
- [ ] Owner confirms copyright owner, category, age-rating answers, pricing/territories and any trader/legal requirements that apply.
- [ ] Owner selects only a verified public-eligible build for 1.0 and supplies complete Review Information.
- [ ] Owner uploads accurate iPhone and iPad screenshots; generated banner concepts remain separate creative input, never evidence of in-app behavior.
- [ ] Owner makes a release-setting decision deliberately; no release-setting value is asserted or changed here.

## Source facts used by this packet

- `Package.swift` declares macOS 15 and Swift tools 6.2. `clients/Mirador/project.yml`
  declares iOS 26, iPhone+iPad family, bundle ID `com.mirador.client`, and source
  version defaults `0.1.0 (1)`.
- The client builds `ws://<host>:<port>/ws/video` and `/ws/input`, decodes H.264 in
  `AVSampleBufferDisplayLayer`, and sends input to the selected host. Its Info.plist
  declares Local Network usage and an existing arbitrary-loads ATS exception for
  LAN/Tailscale compatibility.
- Per-profile host/name/port metadata is stored in UserDefaults; the token is stored
  in Keychain. The privacy manifest declares no tracking or collected-data types and
  declares the UserDefaults required-reason code CA92.1.
- The host gates requests with its token, captures only while a viewer is connected,
  and injects received input. These are implementation facts, not a blanket security,
  privacy, latency, or availability warranty.

Exact local references and the limitations of these facts are in
[DISCLOSURES.md](DISCLOSURES.md).
