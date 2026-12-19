[← README](../README.md)

# uranus

Apple Silicon MacBook running nix-darwin, used headless with the lid closed as
a remote iOS development machine for T3 Code. It runs the T3 Code app, Xcode
and the iOS Simulator, and is reached over SSH and Screen Sharing through
Tailscale.

**Contents:** [Setting up](#setting-up) · [Xcode](#xcode) · [Staying awake](#staying-awake) · [Reaching it](#reaching-it) · [After a reboot](#after-a-reboot) · [Everyday use](#everyday-use)

## Setting up

Follow [Setting up a new Mac](mercury.md#setting-up-a-new-mac) in mercury's
guide, with these differences:

- Name the host when running the script: `./scripts/mac-setup.sh uranus`.
- uranus has no App Store-only apps except Xcode, but still sign in to the
  App Store first so `mas` can install Xcode.
- Sign in to 1Password, Tailscale, `gh`, Claude Code, OpenCode, Antigravity
  CLI (`agy`) and T3 Code (with T3 Connect). Grok Build isn't installed here.
- Set up Xcode, see [Xcode](#xcode).
- Sign in to OpenBot with the same account as mercury and saturn, and connect
  its providers (see [OpenBot](saturn.md#openbot)).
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

## After a reboot

Auto-login is off, so FileVault stays on. After a reboot, nobody is logged in:
the Tailscale app, T3 Code and the simulator stay down until you log in. Log in
at the machine, or over Screen Sharing from the same LAN (Tailscale isn't up
yet).

## Everyday use

The `just` commands from [mercury](mercury.md#everyday-use) work the same way
here; run them on uranus (over SSH) so they build the `uranus` host.
