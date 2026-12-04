[← README](../README.md)

# mercury

Apple Silicon MacBook running nix-darwin, Homebrew and Home Manager.

**Contents:** [Setting up a new Mac](#setting-up-a-new-mac) · [Everyday use](#everyday-use) · [App settings](#app-settings) · [Installing apps](#installing-apps) · [App permissions after updates](#app-permissions-after-updates) · [browse](#browse)

## Setting up a new Mac

Sign in to the App Store first. `mas` can't sign in for you, and Velja won't
install without it.

Clone this repo over HTTPS and run:

```bash
./scripts/mac-setup.sh
```

The script skips steps that are already done, so it's safe to run again. It:

1. Installs [Homebrew](https://brew.sh). nix-darwin uses Homebrew but doesn't
   install it.
2. Installs Nix with the official installer.
3. Waits for you to download `keys.txt` (the personal age key) from 1Password
   into `~/Downloads`, then moves it to
   `~/Library/Application Support/sops/age/keys.txt`. Without it, the GitHub
   key can't be decrypted and git signing won't work.
4. Installs casks whose installers need `sudo` (Tailscale), since
   `brew bundle` can't ask for a password during the switch.
5. Runs the first `darwin-rebuild switch`. It builds the only Mac in the
   flake, or the one named in the first argument
   (`./scripts/mac-setup.sh mercury`).
6. Sets fish as the login shell and switches the repo's remote to SSH.

After that, sign in to the apps:

1. 1Password: sign in, then turn on Settings → Developer → Use the SSH agent.
   SSH to every host except GitHub goes through it
   (`modules/apps/1password-mac.nix`).
2. Tailscale: open the app and log in.
3. GitHub CLI: run `gh auth login`. Git already works over SSH with the sops
   key, but `gh` needs its own token.
4. Claude Code, OpenCode, Grok Build, Antigravity CLI (`agy`) and T3 Code:
   sign in to each. In T3 Code, also sign in to T3 Connect, and enter the
   CLIProxyAPI management key (`cliproxyapi_management_key` in
   `secrets/saturn.yaml`) for the cliproxy usage-limit source the switch adds.
5. agento11y needs no sign-in. It runs in local mode, so Claude Code sessions
   stay on this machine; open its app with `agento11y local open`. Its Claude
   Code plugin is enabled by the switch, and Claude Code installs it from
   GitHub on first start. To backfill older sessions, run
   `agento11y history import claude-code --local`.
6. Other apps (Tinycast, Hex, Slack, Spotify, Zoom, Obsidian, OrbStack, ...):
   sign in or grant permissions when each one asks.
7. browse, which lets agents use Chrome, isn't managed by this repo. Install
   it by hand, see [browse](#browse).

The switch installs Xcode from the App Store (`modules/apps/xcode.nix`).
Point the command line tools at it, accept the license and add the iOS
platform (about 8 GB):

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
xcodebuild -downloadPlatform iOS
```

For other devices to reach T3 Code's server on mercury, set its server
exposure to network-accessible in the app. That setting is stored in
`~/.t3/userdata/desktop-settings.json` (`serverExposureMode`), which this repo
doesn't manage.

wpf needs a one-time setup, which asks for the admin password. It trusts its
local CA in the keychain, installs a helper for `/etc/hosts` and starts its
daemon on ports 80 and 443:

```bash
wpf setup --autostart
```

`wpf uninstall` reverses it.

## Everyday use

`just` lists every command. They build the host named after the machine's
hostname.

```bash
just switch     # apply config changes
just update     # update all inputs (then run just switch)
just rollback   # go back to the previous generation
just gc         # delete generations older than 30 days (also runs weekly)
just sync       # copy app settings changed in their UIs back into the repo
```

## App settings

T3 Code, Hex, Tinycast and Vorssaint settings are kept in their modules in
`modules/apps/` (T3 Code's in `t3code-settings.nix`). Each
switch writes them over the settings on disk, and Vorssaint also reapplies
them every time it starts.

To keep a change you made in one of these apps, run `just sync` (or
`just sync hex` for one app), check the diff and commit it. The command quits
Hex and Vorssaint first so they save their settings, updates only the values
the repo already sets, and lists any settings the repo doesn't set yet. To
manage another app's settings this way, keep them in a
`<app>Settings = { ... };` block in the `let` at the top of the app's module,
and add the app to `APPS` in `scripts/sync-settings.py`.

Quit Hex before switching, or it may overwrite the new settings with the ones
it has in memory.

Tinycast reads its settings from `~/.config/tinycast/settings.json` only while
Settings → Backup → Settings File is on, and only the app can turn it on. After
a fresh install, turn it on and choose Import, so the file the switch wrote
applies. Quicklinks, snippets and notes aren't in the file; back them up with
Settings → Backup.

InputLock's settings aren't managed. After a fresh install, pick the mic in its
menu bar menu and turn on Launch at Login. The chosen device is stored by its
CoreAudio UID, which differs between Macs.

## Installing apps

- Small CLI tools go in `modules/cli/dev.nix` (every host) or
  `modules/mac/user.nix` (Mac only). A tool with its own config gets its own
  module in `modules/cli/`.
- Each GUI app gets its own module in `modules/apps/`, which installs it and
  holds its config. Import it from the host.
- Use nixpkgs where possible. Unfree apps also need to be added to
  `allowedUnfreePackages` in their module.
- Use a Homebrew cask for apps that aren't in nixpkgs or that must be in
  `/Applications` (like 1Password), and `mas` for App Store apps.

Before moving a Mac app to nixpkgs, check that cache.nixos.org has it for
`aarch64-darwin`, or that it's an unfree app nixpkgs only repackages (those
aren't cached, but they only download the vendor's build). For example,
`ghostty` doesn't build on macOS, so the Mac uses `ghostty-bin`.

GUI apps from nixpkgs update with `just update`, not through their own
updaters.

The config is the full list of Homebrew packages. Each switch uninstalls any
formula or cask that isn't in it, including ones installed by hand with
`brew install`, so add new ones to a module instead. Uninstalling keeps the
app's data in `~/Library`. It also tries to uninstall App Store apps that
aren't listed (`masApps`); that step needs `sudo`, which the switch can't ask
for, so it fails the switch instead of removing the app. Add App Store apps to
a module as well.

## App permissions after updates

macOS ties privacy permissions (Screen Recording, Accessibility, Camera,
Microphone, ...) to an app's code signature. Apps signed by their developer
keep their permissions when they update. Some nixpkgs apps are only ad-hoc
signed: currently Obsidian, Spotify and Zoom. After an update, macOS treats
them as a new app, and the permission stops working even though it still
shows as on. Turning it off and on again doesn't fix it.

To fix it, remove the app with the − button in System Settings → Privacy &
Security and grant the permission again, or reset it from a terminal and
restart the app:

```bash
# Find the app's bundle ID, then reset it (or a single service, e.g. ScreenCapture)
defaults read "/Applications/Nix Apps/zoom.us.app/Contents/Info.plist" CFBundleIdentifier
tccutil reset All <bundle-id>
```

To check whether an app is affected, run
`codesign -dv "/Applications/Nix Apps/<App>.app"`. `Signature=adhoc` means it
is.

## browse

[browse](https://opencode.ai/browse) lets agents (Claude Code, OpenCode, ...)
drive Chrome through a browser extension, using the logins and tabs already
there. It's installed by hand, not by this repo, and updates itself.

Install it, then follow the prompt to add the extension to Chrome and pair it:

```bash
curl -fsSL https://opencode.ai/browse/install | bash
```

The installer:

- puts the `browse` binary in `~/.local/bin`
- adds an MCP server to the agents you choose (for Claude Code, the
  `browse` entry in `~/.claude.json`). Pass `--agent claude opencode` to
  choose them without the picker, or run `browse install --agent <name>` later
  to add another agent.
- keeps its files in `~/.config/browse`, `~/.local/share/browse`,
  `~/.local/state/browse` and `~/.cache/browse`
- runs a relay on `127.0.0.1:19988`, which agents start when they need it

Restart the agent afterwards so it loads the new MCP server.

```bash
browse status      # version, agents, relay and the connected browser
browse pair        # pair another browser or profile
browse update      # update now (it also updates itself)
browse uninstall   # remove it from the agents and delete its files
```

To manage it with Nix instead, package the npm tarball
(`@opencode/browse-darwin-arm64`) at a pinned version and hash, set
`OPENCODE_BROWSER_AUTO_UPDATE=off` so it doesn't update itself, and declare
the MCP server (`browse mcp`) in `modules/cli/claude-code.nix`. The extension
still has to be added and paired by hand.
