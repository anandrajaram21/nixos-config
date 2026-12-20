[← README](../README.md)

# mercury

Apple Silicon MacBook running nix-darwin, Homebrew and Home Manager.

**Contents:** [Setting up a new Mac](#setting-up-a-new-mac) · [Everyday use](#everyday-use) · [App settings](#app-settings) · [Installing apps](#installing-apps) · [OpenBot](#openbot) · [App permissions after updates](#app-permissions-after-updates) · [browse](#browse)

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
4. Installs casks whose installers need `sudo` (Tailscale, Zoom), since
   `brew bundle` can't ask for a password during the switch.
5. Runs the first `darwin-rebuild switch` for the Mac named in the first
   argument (`./scripts/mac-setup.sh mercury`). With only one Mac in the
   flake, the argument can be left out.
6. Sets fish as the login shell and switches the repo's remote to SSH.

After that, sign in to the apps:

1. 1Password: sign in, then turn on Settings → Developer → Use the SSH agent.
   SSH to every host except GitHub goes through it
   (`modules/apps/1password-mac.nix`).
2. Tailscale: open the app and log in.
3. GitHub CLI: run `gh auth login`. Git already works over SSH with the sops
   key, but `gh` needs its own token.
4. Claude Code, OpenCode, Antigravity CLI (`agy`) and T3 Code:
   sign in to each. In T3 Code, also sign in to T3 Connect, and sign in to
   Antigravity from T3 itself (Settings → Providers → Antigravity → Change
   account), even if `agy` is already signed in. `agy` 1.5 keeps its sign-in
   in the Keychain, which T3 shows as "Authenticated", but T3's usage limits
   only read the token file a sign-in from T3 writes to its profile under
   `~/.t3/userdata/providers/antigravity/`. Without it, T3 warns
   "Antigravity: Sign in with Google to see Antigravity limits".
   For the work account, run `claude-work auth login` (add `--sso` if your
   company uses it). It keeps its own config in `~/.claude-work`, separate
   from `claude`, and doesn't go through cliproxy
   (`modules/cli/claude-code-work.nix`).
5. T3 Code's CLIProxy usage limits: the switch adds the "CLIProxy" source
   (CLIProxyAPI runs on uranus, see [CLIProxyAPI](uranus.md#cliproxyapi)),
   but not its management key. T3 keeps that key in its own secret store,
   which Nix can't write to, so paste it in by hand once per Mac: in T3,
   Settings → Usage limits → CLIProxy → management key. Copy it with
   `sops -d --extract '["cliproxyapi_management_key"]' secrets/common.yaml | pbcopy`.
   It stays across switches. Until it's entered, T3 warns "CLIProxy: No
   management key configured".
6. OpenBot: sign in, then connect the providers (Claude, Codex, ...) for the
   Mac's own agents. See [OpenBot](#openbot).
7. Other apps (Tinycast, Hex, Slack, Spotify, Zoom, Obsidian, OrbStack, ...):
   sign in or grant permissions when each one asks.
8. Ardia is the browser. Velja is the system default and passes links on, so
   open Velja's settings and pick Ardia as its browser
   (`modules/apps/ardia-mac.nix`). Ardia updates itself.
9. browse, which lets agents use Chrome, isn't managed by this repo. Install
   it by hand, see [browse](#browse).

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

Ardia's GitHub Colorblind theme (`~/.config/ardia`) sets its accent, text and
panel colours, but not the window colour, which Ardia keeps per space. Set it
in Settings → Appearance: one colour, a muted dark blue near `#0D1117`, with
no noise.

InputLock's settings aren't managed. After a fresh install, pick the mic in its
menu bar menu and turn on Launch at Login. The chosen device is stored by its
CoreAudio UID, which differs between Macs.

## Installing apps

- Small CLI tools go in `modules/cli/dev.nix` (every host) or
  `modules/mac/user.nix` (Mac only). A tool with its own config gets its own
  module in `modules/cli/`.
- Each GUI app gets its own module in `modules/apps/`, which installs it and
  holds its config. Import it from the host.
- GUI apps are Homebrew casks (`homebrew.casks`), or come from the App Store
  through `mas`. They update themselves. Their config can still come from
  Home Manager; for a `programs.<app>` module, set `package = null` so it
  only writes the config (see `ghostty-mac.nix`).
- Command-line tools come from nixpkgs. Unfree ones also need to be added to
  `allowedUnfreePackages` in their module. Before adding one, check that
  cache.nixos.org has it for `aarch64-darwin`.

OpenBot is the one GUI app still built by Nix, because it has no cask (see
[OpenBot](#openbot)). It lands in `/Applications/Nix Apps`.

The config is the full list of Homebrew packages. Each switch uninstalls any
formula or cask that isn't in it, including ones installed by hand with
`brew install`, so add new ones to a module instead. Uninstalling keeps the
app's data in `~/Library`. It also tries to uninstall App Store apps that
aren't listed (`masApps`); that step needs `sudo`, which the switch can't ask
for, so it fails the switch instead of removing the app. Add App Store apps to
a module as well.

## OpenBot

mercury and uranus run the [OpenBot](https://openbot.run) Mac app
(`modules/apps/openbot-mac.nix`), signed in to the same account. Each runs its
own agents on that Mac and lists the other as an extra server; agents,
conversations and provider sign-ins aren't shared between them. It has no
Homebrew cask, so Nix builds it from the official release and its updater is
off. To upgrade, change `version` and `hash` in the module, and keep both Macs
on the same version.

## App permissions after moving an app

macOS ties privacy permissions (Screen Recording, Accessibility, Camera,
Microphone, ...) to an app's code signature and path. Casks are signed by
their developers and keep their permissions when they update. An app that
moves from `/Applications/Nix Apps` to a cask in `/Applications` counts as a
new app, so grant its permissions again. If an old entry still shows as on but
doesn't work, remove it with the − button in System Settings → Privacy &
Security, or reset it and restart the app:

```bash
tccutil reset All "$(osascript -e 'id of app "zoom.us"')"
```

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
