[← README](../README.md)

# 💻 mercury

The Apple Silicon MacBook: nix-darwin, Homebrew and Home Manager.

**Contents:** [Fresh setup](#fresh-setup) · [Everyday use](#everyday-use) ·
[App settings](#app-settings) · [Installing apps](#installing-apps) ·
[Permissions after updates](#app-permissions-after-updates)

## Fresh setup

> [!IMPORTANT]
> Sign in to the App Store first. `mas` can't sign in for you, so Velja won't
> install otherwise.

Clone this repo over HTTPS, then run:

```bash
./scripts/mac-setup.sh
```

The script is safe to re-run; it skips anything already done. It:

1. **Installs [Homebrew](https://brew.sh).** nix-darwin runs `brew bundle`
   but doesn't install Homebrew itself.
2. **Installs Nix** with the official installer, so nix-darwin can manage it.
3. **Places the age key.** It waits for you to download `keys.txt` (the
   personal age key) from 1Password into `~/Downloads`, then moves it to
   `~/Library/Application Support/sops/age/keys.txt`. Without it the GitHub
   key can't be decrypted, and git signing won't work.
4. **Installs casks that need `sudo`** (Tailscale). Their `.pkg` installers
   ask for a password, which `brew bundle` can't do mid-switch.
5. **Runs the first switch:** `darwin-rebuild switch --flake .#mercury`. Pass
   another host name as the first argument to use that instead.
6. **Finishes up:** makes fish the login shell and points the repo's remote
   at SSH.

### After the first switch

Apps, dotfiles and macOS preferences all come from this repo. What's left is
signing in:

- [ ] **1Password:** sign in, then turn on **Settings → Developer → Use the SSH
      agent**. Every SSH host except GitHub authenticates through it
      (`modules/home/apps/1password.nix`).
- [ ] **Tailscale:** open the app and log in.
- [ ] **GitHub CLI:** run `gh auth login`. Git already works over SSH with the
      sops key, but `gh` needs its own token for the API.
- [ ] **Coding agents:** sign in to Claude Code, OpenCode, Grok Build,
      Antigravity CLI (`agy`) and T3 Code. In T3 Code, also sign in to T3
      Connect.
- [ ] **Everything else** (Raycast, Hex, Slack, Spotify, Zoom, Obsidian,
      OrbStack, …): sign in or grant permissions as each app asks on first
      launch.

> [!NOTE]
> For other devices to reach mercury's T3 Code server, set its server
> exposure to network-accessible in the app. That setting lives in
> `~/.t3/userdata/desktop-settings.json` (`serverExposureMode`), which this
> repo doesn't manage.

## Everyday use

Run `just` on its own to list every recipe.

| Command | Does |
|---|---|
| `just switch-mercury` | Apply config changes |
| `just update` | Update every flake input (then switch) |
| `just rollback-mercury` | Go back to the previous generation |
| `just gc` | Delete generations older than 30 days (also runs weekly) |
| `just sync` | Copy settings changed in apps' UIs back into the repo |

## App settings

T3 Code, Hex and Vorssaint settings are pinned in `modules/home/apps/`. Every
switch writes them over what's on disk, and Vorssaint also reapplies them each
time it launches.

To keep a change you made in an app's settings window:

1. Run `just sync`, or `just sync hex` for a single app. It quits Hex and
   Vorssaint first so they save, rewrites only the values the repo already
   pins, and lists settings the app has that the repo doesn't pin yet.
2. Review the diff and commit it.

To pin another app's settings, add it to `APPS` in
`scripts/sync-settings.py`.

> [!WARNING]
> Quit Hex before switching. Otherwise it may save its in-memory settings over
> the freshly merged file.

## Installing apps

| What | Where |
|---|---|
| CLI tool, every host | `modules/home/dev.nix` |
| CLI tool, Mac only | `modules/home/mac-user.nix` |
| GUI app | its own brick in `modules/system/apps/`, imported from the host |
| That app's config | a brick with the same name in `modules/home/apps/` |

An app brick installs from nixpkgs where possible (adding unfree apps to
`allowedUnfreePackages` in that brick). Homebrew casks cover apps missing from
nixpkgs or that must live directly in `/Applications` (like 1Password), and
`mas` covers App Store apps.

Before moving a Mac package to nixpkgs, check that cache.nixos.org has it for
`aarch64-darwin`, or that it's an unfree app nixpkgs only repackages (those
aren't cached, but just download the vendor's build). For example, plain
`ghostty` doesn't build on macOS, so the Mac uses `ghostty-bin`.

Good to know:

- GUI apps from nixpkgs update with `just update`, not their own updaters.
- Removing a Homebrew package from the config doesn't uninstall it, because
  `homebrew.onActivation.cleanup` is `"none"`. Set it to `"uninstall"` to
  make the list authoritative.

## App permissions after updates

macOS remembers privacy permissions (Screen Recording, Accessibility, Camera,
Microphone, …) by an app's code signature. Apps signed by their developer keep
their permissions across updates, but some nixpkgs apps are only ad-hoc
signed: currently **Obsidian, Spotify and Zoom**.

After such an app updates, macOS treats it as a new app. The old permission
silently stops working even though its switch still shows as on, and toggling
it off and on doesn't help. Instead, either:

- remove the app's entry with the **−** button in **System Settings → Privacy
  & Security** and grant it again, or
- reset it from a terminal, then relaunch the app:

```bash
# Find the app's bundle ID, then reset it (or one service, e.g. ScreenCapture)
defaults read "/Applications/Nix Apps/zoom.us.app/Contents/Info.plist" CFBundleIdentifier
tccutil reset All <bundle-id>
```

To check whether an app is affected, run
`codesign -dv "/Applications/Nix Apps/<App>.app"` and look for
`Signature=adhoc`.
