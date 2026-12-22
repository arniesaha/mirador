<p align="center">
  <img src="assets/mirador-logo.png" width="120" alt="Mirador logo" />
</p>

<h1 align="center">Mirador</h1>

<p align="center"><em>Real-time VNC for macOS — view and control your Mac from your iPhone &amp; iPad.</em></p>

Mirador streams your Mac's screen as **hardware-encoded H.264** over a WebSocket and relays
keyboard / trackpad / touch input back — a low-latency remote desktop that feels far smoother than
traditional VNC. It includes a tiny macOS host service, a zero-install browser viewer, and a native
universal **SwiftUI app for iPhone &amp; iPad**.

> ⚠️ **Experimental.** LAN / Tailscale-first, token-authenticated, **no public relay**. Treat input
> injection as sensitive (see [Security](#security)).

<p align="center">
  <img src="assets/screenshot-ipad.png" width="520" alt="Mirador streaming a Mac desktop to iPad" />
</p>

## How it works

```
ScreenCaptureKit ─▶ VideoToolbox H.264 (hardware, High profile)
        │
        ├─▶  /ws/video  (binary WebSocket)  ─▶  Safari WebCodecs → <canvas>   (browser viewer)
        │                                   └▶  AVSampleBufferDisplayLayer    (native app)
        └─▶  /stream.mjpg  (MJPEG fallback for browsers without WebCodecs)

iPhone / iPad ─▶  /ws/input  (keyboard · trackpad · touch, JSON)  ─▶  CGEvent injection
```

- **Idle = zero cost.** No ScreenCaptureKit or VideoToolbox runs until a viewer connects; the
  pipeline tears down when the last one disconnects (idle RSS ~12 MB).
- **Lean.** H.264 is ~6× lighter than the MJPEG path at equal fps/resolution, and collapses to a
  trickle on a static screen.
- **Native = lowest latency.** The iOS app decodes over a raw socket, so it connects directly on the
  LAN with no HTTPS hop (the browser's WebCodecs needs a secure context — see Security).

## Repo layout

| Path | What |
| --- | --- |
| `Sources/Mirador/` | macOS host service (capture, H.264 encode, HTTP/WebSocket server, input injection) |
| `web/` | Browser viewer (`viewer.html` + assets) |
| `clients/Mirador/` | Native universal SwiftUI app (iPhone &amp; iPad) — built with XcodeGen |
| `scripts/` | Signing + LaunchAgent install/uninstall, live-verify, perf harness |
| `launchd/` | LaunchAgent template |
| `docs/measurements.md` | Performance baselines &amp; methodology |

## Quick start

### 1. Run the host (macOS 15+)

Follow [Set up your Mac](https://arniesaha.github.io/mirador/setup.html) for prerequisites,
script inspection, local signing, permissions and connection steps. From a stable checkout
in your logged-in desktop session, run these commands after reviewing the scripts.

```sh
# stable code-signing identity so Screen Recording / Accessibility grants persist across rebuilds
./scripts/setup-signing-identity.sh
./scripts/install-launchagent.sh install
```

Grant **Screen Recording** and **Accessibility** to `bin/mirador` in System Settings →
Privacy &amp; Security. The per-user service listens on port `8787`. Keep `~/.mirador-token`,
the installed LaunchAgent plist and installation output private.

### 2. Browser viewer

Open `http://<mac-ip>:8787/?token=<token>` on any device on your network.
> Safari's WebCodecs requires a **secure context**, so over a plain LAN IP the browser uses the
> MJPEG fallback. For hardware H.264 in the browser, serve over HTTPS — e.g. `tailscale serve 8787`
> and open the `https://<host>.ts.net/` URL.

### 3. Native app (iPhone / iPad)

```sh
brew install xcodegen
cd clients/Mirador
xcodegen generate
open Mirador.xcodeproj   # set your Development Team, pick your device, Run
```

Enter your Mac's host/IP (or Tailscale name), port `8787`, and the token. The native app uses
hardware H.264 directly over `ws://` — no HTTPS needed.

## Security

- Capability **token** required on every endpoint (`?token=` or `X-Mirador-Token`).
- Designed for **LAN and Tailscale/VPN**; there is **no public relay**.
- Input injection gives real keyboard and mouse control of your Mac. Use only trusted networks
  or a private VPN. Never forward the service port to the public internet.

## Development

For automatic display recovery and optional plugged-in remote availability, see
[Sleep and wake](docs/sleep-wake.md).

```sh
swift build && swift test     # host service + 80 tests
./scripts/measure.sh          # performance harness (capture / encode / latency)
```

## License

[MIT](LICENSE) © 2026 Arnab Saha.
