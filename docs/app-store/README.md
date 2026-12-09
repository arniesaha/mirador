# Mirador App Store preparation packet

Prepared 2026-12-08 (Pacific) from commit `8e4c8810d1ea7490a7138cba21c4ad19e7efeebc`.
This is a review packet, not an App Store Connect edit, upload, submission, release,
or approval claim. It records the supplied readback and source review so the owner can
make the remaining decisions after the Dec 9 physical test.

## Index

- [Disclosure and provenance preparation](DISCLOSURES.md): source facts, privacy,
  export, age-rating/category preparation, URL and asset provenance.
- [Review access, build, assets, and Dec 9 checklist](REVIEW-AND-RELEASE.md): the
  reviewer-access blocker, version/build disposition, screenshot plan, and acceptance run.

## Scope and current status

| Item | State | Evidence / next owner action |
| --- | --- | --- |
| iOS app record | **Observed** | `com.mirador.client`, Apple ID `6844787313`; public iOS version `1.0` is **Prepare for Submission**. Readback supplied 2026-12-08 about 20:06 Pacific. |
| Localization coverage | **Partially observed** | Only primary visible `English (Canada)` was inspected. Do not infer other locales. |
| Version listing text | **Absent in observed en-CA form** | Promotional text, description, keywords, support URL, marketing URL, and copyright were empty. The draft below is not saved. |
| Build | **Absent** | No build selected for version 1.0. Fresh all-status App Store Connect build inventory is required before any public path. |
| Review information | **Incomplete** | “Demo account required” checkbox observed true; username, password, contact, and notes empty. Do not invent personal contact data. |
| Release setting | **Observed** | “After approval” is checked; manual is false. This is an observation, not a recommendation or an edit. |
| Privacy / age rating / category / agreements / pricing / territories | **Not queried** | No claim is made about their current values or saved state. |
| Public readiness | **Blocked** | Review access, public-build inventory/selection, required metadata and assets, and owner decisions remain open. See linked documents. |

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
| Support URL | **Do not enter a repository/issues URL as final support.** Create a public support page with real contact information, then test it and enter its HTTPS URL. | Required; current candidate is missing. |
| Marketing URL | Possible interim candidate: `https://github.com/arniesaha/mirador` after owner confirms it is intended as public product information. | Optional; read-only check returned HTTP 200 on 2026-12-08. A repository is not a substitute for support or privacy pages. |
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
- [ ] Owner chooses and publishes a real support/contact page; then re-checks its public HTTPS response.
- [ ] Owner publishes a public privacy-policy URL and completes the privacy questionnaire from the final app/data flow.
- [ ] Owner confirms copyright owner, category, age-rating answers, pricing/territories and any trader/legal requirements that apply.
- [ ] Owner selects only a verified public-eligible build for 1.0 and supplies complete Review Information.
- [ ] Owner uploads accurate iPhone and iPad screenshots; generated banner concepts remain separate creative input, never evidence of in-app behavior.
- [ ] Owner makes a release-setting decision deliberately. The observed “After approval” value is preserved here as readback only.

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
