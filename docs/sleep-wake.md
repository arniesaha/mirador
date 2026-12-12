# Sleep, display wake and remote availability

Mirador wakes the display **before** discovering capture targets, retries transient
startup failures with a bounded budget, and rebuilds capture after macOS wake or a
ScreenCaptureKit terminal error. It retains the existing authenticated connection
while rebuilding capture. When the last viewer disconnects, startup retries are
cancelled and capture/display-awake resources are released.

The native app does not report green/connected until its decoder produces video.
It retries if no first video arrives within 20 seconds or a WebSocket heartbeat is
unanswered for 10 seconds, with capped reconnect backoff. Returning from the app's
background state replaces suspended sockets. A static desktop is not treated as
a failure just because it stops emitting new frames. A transport that is offline
is not proof of sleep; the UI describes possible causes rather than guessing.
The authenticated metrics endpoint adds `captureRunning` so the app also detects
an unavailable capture pipeline after previously receiving video, even when the
socket remains healthy. Older hosts that omit the field retain startup/heartbeat
checks, but should be updated for complete capture-failure detection.

## Keep a plugged-in Mac available between viewers

A fully sleeping Mac cannot run Mirador, respond to its network connection, or
process its display-wake request. For unattended access, opt into the host's
AC-only availability mode when installing/updating on that Mac:

```sh
git pull --ff-only
MIRADOR_KEEP_AVAILABLE_ON_AC=1 ./scripts/install-launchagent.sh install
```

This prevents **idle system sleep only while on AC power**, including when no
viewer is connected. It does not keep the display lit between viewers. Unplugging
releases the availability assertion; reconnecting power restores it. Normal
active-viewer assertions apply separately while streaming. The option defaults
off for new installations and is retained across later installer updates.

To disable it:

```sh
MIRADOR_KEEP_AVAILABLE_ON_AC=0 ./scripts/install-launchagent.sh install
```

This is not Wake-on-LAN and does not override explicit Sleep, ordinary closed-lid
sleep, logout, FileVault pre-login, the password lock or managed-device policy.
Keep the lid open for predictable laptop availability unless using a supported
macOS clamshell configuration. Wake/unlock the Mac normally when required. The
host needs an existing logged-in graphical session and legitimate Screen Recording
and Accessibility grants; sleep recovery does not bypass those requirements.

The installer retains the Mac's existing token, signing identity, explicitly
configured display and availability preference. An explicit
`MIRADOR_DISPLAY_NAME=""` resets capture to the default display.

## Acceptance on the actual Mac

1. With the lid open and the host awake, let only the display idle-sleep, connect
   from the app, and verify moving content plus pointer/keyboard input.
2. Disconnect during display startup and confirm no capture/assertions are left
   behind (`pmset -g assertions`, inspect only relevant process entries).
3. Sleep/wake the Mac with a viewer connected; verify capture resumes or the app
   reconnects and receives fresh video without restarting the host.
4. With AC availability enabled, disconnect the viewer and let the display turn
   off. Confirm the Mac remains reachable, then reconnect and verify fresh video.
5. Unplug/replug power without a viewer; verify only the AC availability assertion
   is released/restored. Battery sleep and corporate lock policy must still apply.
6. Check both iPhone and iPad: initial waiting/offline messages, reachable Disconnect,
   foreground return, and switching to another saved Mac with no stale retry.

Unit/simulator checks do not prove hardware power behavior. Record actual-device
results separately; do not deliberately sleep a shared production Mac to simulate
this acceptance without coordinating its other workloads.
