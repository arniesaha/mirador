# Set up another Mac (including a MacBook)

Each Mac runs its own Mirador host with its own token. The iPhone/iPad app stores
separate saved Mac profiles; do not copy Studio's token or signing keychain.

## Requirements

- macOS 15 or later, a logged-in graphical session and an awake Mac.
- Swift 6.2 or later (`swift --version`), normally supplied by Xcode 26+ or matching Command Line Tools.
- Git and Python 3 (`git --version`, `python3 --version`). No XcodeGen or Apple Developer membership is needed for the host.
- Phone and Mac reachable on the same LAN, or an approved Tailscale/VPN connection.
- On a managed work Mac, the required screen-capture/remote-control permissions must be permitted by its administrator.

## Install from Terminal on the MacBook

```sh
git clone https://github.com/arniesaha/mirador.git
cd mirador
./scripts/setup-signing-identity.sh
./scripts/install-launchagent.sh install
```

The first command creates a local host-signing identity in a dedicated keychain;
the installer builds/signs the host and registers a per-user login LaunchAgent.
Keep the checkout at this path: the agent runs `bin/mirador` inside it.
The token is generated locally in `~/.mirador-token`; keep it private.

The normal default is the Mac's main display, not a Studio-only virtual display.
For an existing named display, explicitly install with:

```sh
MIRADOR_DISPLAY_NAME="Your Display Name" ./scripts/install-launchagent.sh install
```

A virtual display/BetterDisplay is optional, not installed by these steps.

## macOS permissions

In System Settings → Privacy & Security, grant **Screen Recording** (called
**Screen & System Audio Recording** on some versions) and **Accessibility** to
`bin/mirador` inside your checkout. Use the file picker / Command-Shift-G to select
its full path if necessary. Allow incoming connections if the firewall prompts.
After granting permissions:

```sh
./scripts/install-launchagent.sh restart
```

## Add the MacBook on the phone

Open Mirador → Add Mac. Set a distinct name such as **Work MacBook**, the Mac's LAN
IP or Tailscale address/name (no `http://` prefix), port **8787**, and this Mac's token.
To copy the token locally without printing it:

```sh
pbcopy < ~/.mirador-token
```

Transfer it privately to the phone and paste it into the profile's Token field.
Connect, verify video and mouse/keyboard input, then disconnect and switch back to
Studio to verify that each saved profile uses its own credential.
Do not expose port 8787 publicly; use LAN or an approved private VPN.

## Check and maintain

```sh
launchctl print "gui/$(id -u)/com.mirador.host"
tail -n 30 ~/Library/Logs/mirador.err.log
./scripts/install-launchagent.sh restart
```

`launchctl print` may display the token; do not post its raw output.
“Bad response from the server” can indicate a rejected WebSocket handshake:
check the address, port and this Mac's token. No video after connection: check
Screen Recording permission, awake/unlocked desktop and any configured display name.
Video but no input: check Accessibility permission.

For updates, run `git pull --ff-only` and `./scripts/install-launchagent.sh install`
in the same checkout. This rebuilds/restarts the host while preserving its local
token and stable signing identity. Reapply an explicit display-name override if used.
