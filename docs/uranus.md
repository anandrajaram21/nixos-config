[← README](../README.md)

# uranus

Apple Silicon MacBook running nix-darwin, used headless with the lid closed as
a remote iOS development machine for T3 Code. It runs the T3 Code app, Xcode
and the iOS Simulator, and CLIProxyAPI for both Macs' coding agents. It's
reached over SSH and Screen Sharing through Tailscale.

**Contents:** [Setting up](#setting-up) · [Xcode](#xcode) · [Staying awake](#staying-awake) · [Reaching it](#reaching-it) · [CLIProxyAPI](#cliproxyapi) · [After a reboot](#after-a-reboot) · [Everyday use](#everyday-use)

## Setting up

Follow [Setting up a new Mac](mercury.md#setting-up-a-new-mac) in mercury's
guide, with these differences:

- Name the host when running the script: `./scripts/mac-setup.sh uranus`.
- uranus has no App Store-only apps except Xcode, but still sign in to the
  App Store first so `mas` can install Xcode.
- Sign in to 1Password, Tailscale, `gh`, Claude Code, OpenCode, Antigravity
  CLI (`agy`) and T3 Code (with T3 Connect).
- In T3 Code, paste the CLIProxy management key, as on mercury (see step 5
  of mercury's [app sign-ins](mercury.md#setting-up-a-new-mac)). It isn't
  set by the config.
- Sign in to Antigravity from T3 here too (step 4 on mercury).
  Its Google sign-in opens a browser on uranus's own screen, so either do it
  over Screen Sharing, or sign in on mercury and copy the token file
  `~/.t3/userdata/providers/antigravity/*/antigravity-acp/antigravity-oauth-token`
  to the same path on uranus.
- Set up Xcode, see [Xcode](#xcode).
- Sign in to OpenBot with the same account as mercury, and connect its
  providers (see [OpenBot](mercury.md#openbot)).
- Sign CLIProxyAPI in to your AI subscriptions, see [CLIProxyAPI](#cliproxyapi).
- In T3 Code, set the server exposure to network-accessible so other devices
  can reach it.
- Velja isn't installed here, so choose the default browser (Ardia or
  Helium) in System Settings → Desktop & Dock → Default web browser.
- Vorssaint and Tinycast need their one-time steps from
  [App settings](mercury.md#app-settings).

## Xcode

The switch installs Xcode from the App Store (`modules/apps/xcode.nix`).
Point the command line tools at it, accept the license and add the iOS
platform (about 8 GB):

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
xcodebuild -downloadPlatform iOS
```

Then sign in to your Apple account in Xcode → Settings → Accounts so it can
sign builds.

## Staying awake

Vorssaint's settings (`modules/apps/vorssaint.nix`) keep the Mac awake with
the lid closed. The config doesn't set `pmset` itself. If uranus stops
answering after the lid is shut, check that Vorssaint is running.

## Reaching it

`modules/mac/remote-access.nix` turns on Remote Login (SSH) and Screen
Sharing. SSH accepts the "saturn SSH Key" from 1Password, which mercury offers
through the 1Password agent:

```bash
ssh uranus                 # over Tailscale
open vnc://uranus          # Screen Sharing, for Xcode sign-ins and permission prompts
```

To edit files on uranus from mercury, open Zed's remote projects
(`cmd-shift-p` → "projects: open remote"), add a server with `ssh uranus`
the first time, and Zed remembers it after that. Zed puts its remote server
on uranus by itself; nothing needs installing there.

macOS asks for some permissions (Accessibility, Screen Recording) in a dialog
on screen; use Screen Sharing to answer them.

`darwin-rebuild switch` over SSH needs Full Disk Access, or it stops with
"permission denied when trying to update apps over SSH". It's a privacy
permission that Nix can't grant, so turn it on once: System Settings →
General → Sharing → the (i) next to Remote Login → "Allow full disk access
for remote users".

## CLIProxyAPI

[CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) gives the coding
agents on both Macs (Claude Code, T3 Code's usage limits) one API
endpoint for several AI subscriptions (Claude, Codex, Gemini, Grok and
others), and spreads requests across the accounts signed in to it. Both Macs
reach it at `https://cliproxy.<domain>` (`<domain>` is `homeDomain` in
`owner.nix`), only over Tailscale:

```text
tailnet device → cliproxy.<domain> → uranus's Tailscale IP:443 → Caddy → 127.0.0.1:8317
```

- `modules/services/cliproxyapi-mac.nix` runs CLIProxyAPI as a launchd daemon
  on `127.0.0.1:8317`, as your user, so it starts at boot. Clients need
  `cliproxyapi_api_key`; the management API and
  `https://cliproxy.<domain>/management.html` need
  `cliproxyapi_management_key`.
- `modules/services/caddy-mac.nix` runs Caddy as a launchd daemon on ports 80
  and 443. It serves `*.<domain>` with one wildcard certificate from a
  Cloudflare DNS challenge (`cloudflare_api_token`, an "Edit zone DNS" token
  for that zone only), and drops any request from outside the tailnet.
- DNS: a Cloudflare `A` record points `*.home` at uranus's Tailscale IP
  (`tailscale ip -4`), with proxying off (grey cloud). That address only
  works inside the tailnet.

All three secrets are in `secrets/common.yaml`. To check it works, from either
Mac: `curl -I https://cliproxy.<domain>/v1/models` should answer `401` (no API
key) with a valid certificate.

The OAuth tokens for each account are files in `~/.cli-proxy-api`. Sign in an
account on uranus with the matching flag, for example:

```bash
cliproxyapi -config ~/.cli-proxy-api/config.yaml -claude-login
cliproxyapi -config ~/.cli-proxy-api/config.yaml -codex-device-login
```

`cliproxyapi -h` lists every provider. The config file is rewritten from the
Nix settings and secrets each time the daemon starts, so change settings in
the module (or `cliproxyapi.settings` in the host) rather than in the
management page. The logs are `~/Library/Logs/cliproxyapi.log` and
`~/Library/Logs/caddy.log`. To restart either:
`sudo launchctl kickstart -k system/org.nixos.cliproxyapi` (or
`org.nixos.caddy`).

### Oh My CPA

[Oh My CPA](https://github.com/WizisCool/oh-my-cpa) is a web console for
CLIProxyAPI at `https://omc.<domain>`. Sign in with
`cliproxyapi_management_key`. `modules/services/oh-my-cpa-mac.nix` runs the
prebuilt release as a launchd daemon, turns on CLIProxyAPI's usage
statistics and reads its usage stream, so it keeps a record of every request
(tokens, latency, cost from OpenRouter prices). Only one program can read
that stream. Records that arrive while the console is down are kept by
CLIProxyAPI for up to an hour.

Its database is `~/.oh-my-cpa/oh-my-cpa.db`, encrypted with the key in
`~/.oh-my-cpa/master-key`, which the daemon creates on first start. Back up
both together: the database can't be read without that key. The history
from before the move (saturn's console) was copied in with its key. The
console's own updater is off; to upgrade, change `version` and `hash` in the
module, and never go back to an older version, which can't open a database
a newer one migrated. The log is `~/Library/Logs/oh-my-cpa.log`.

## After a reboot

Auto-login is off, so FileVault stays on. After a reboot, nobody is logged in:
the Tailscale app, T3 Code, the simulator and CLIProxyAPI stay down until you
log in, so mercury's coding agents can't reach CLIProxyAPI until then. Log in
at the machine, or over Screen Sharing from the same LAN (Tailscale isn't up
yet).

## Everyday use

The `just` commands from [mercury](mercury.md#everyday-use) work the same way
here; run them on uranus (over SSH) so they build the `uranus` host.
