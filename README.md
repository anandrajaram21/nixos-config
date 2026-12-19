<div align="center">

<img src="assets/icon.svg" width="96" alt="NixOS logo">

<h1>nixos-config</h1>

<p>Nix configuration for my MacBooks and home server.</p>

<p>
<a href="docs/mercury.md">mercury</a> ·
<a href="docs/saturn.md">saturn</a> ·
<a href="docs/uranus.md">uranus</a> ·
<a href="docs/secrets.md">secrets</a> ·
<a href="docs/adding-a-host.md">adding a host</a> ·
<a href="docs/forking.md">using it yourself</a>
</p>

</div>

<br>

## Hosts

| Host | Machine | System | Guide |
|---|---|---|---|
| **mercury** | Apple Silicon MacBook | macOS, nix-darwin, Homebrew | [docs/mercury.md](docs/mercury.md) |
| **saturn** | Home server, i7-8750H and GTX 1060 | NixOS, disko, headless | [docs/saturn.md](docs/saturn.md) |
| **uranus** | Apple Silicon MacBook, lid closed: remote iOS builds for T3 Code | macOS, nix-darwin, Homebrew | [docs/uranus.md](docs/uranus.md) |

Every host uses Home Manager for user config and
[sops-nix](https://github.com/Mic92/sops-nix) for secrets. Inputs track
`nixos-unstable` and are pinned in `flake.lock`.

## What's in it

| Area | Includes | Hosts |
|---|---|---|
| **Shell** | fish, starship, zoxide, direnv, eza, neovim | all |
| **Git** | git and gh, with SSH commit signing | all |
| **Languages** | Node (fnm), Python (uv), Bun, pnpm, PHP | all |
| **Coding agents** | Claude Code, OpenCode, Antigravity CLI, T3 Code | all |
| **Grok Build** | Grok Build CLI | mercury, saturn |
| **WordPress** | wpf, for local WordPress sites | mercury |
| **macOS** | Dock, trackpad, keyboard, menu bar and lock screen settings; wallpaper | mercury, uranus |
| **Remote access** | macOS SSH and Screen Sharing | uranus |
| **Apps** | Ardia, Ghostty, Rex, 1Password, Tinycast, OrbStack, OpenBot, VS Code, Zed, Obsidian, Slack, Spotify, Zoom and others | mercury |
| **Apps** | T3 Code, Xcode, Ghostty, Rex, VS Code, 1Password, Tailscale, cmux, Ardia, Helium, OrbStack, OpenBot, Tinycast, Vorssaint | uranus |

### saturn services

Each one is served at `https://<name>.<domain>`, reachable only
over Tailscale. `<domain>` is `homeDomain` in `owner.nix`.

| Group | Services |
|---|---|
| **Media** | Jellyfin, Seerr, Sonarr, Radarr, Lidarr, Prowlarr, Bazarr, qBittorrent, slskd, Soularr |
| **Monitoring** | Homepage, Beszel, Scrutiny |
| **Other** | CLIProxyAPI and its Oh My CPA console, T3 Code server, OpenBot server |

## How it's organised

- Each file in `modules/` sets up one thing (an app, a CLI tool, a service, a
  driver) completely: it installs it and writes its config. Modules don't
  import each other.
- Each host's `hosts/<name>/default.nix` is one list of the modules it uses,
  plus anything specific to that machine (hardware, mounts, bus IDs, the
  domain).
- Every import is a plain path. There are no directory loaders.
- A module's home settings (dotfiles, app config) apply only to the owner set
  in `owner.nix`.
- A module that only works on one platform, for an app that also runs on the
  other, is named `<app>-mac.nix` or `<app>-linux.nix`. Each module's first
  line names the platforms it works on.
- Unfree packages are allowed by name, in the module that needs them.
- Server modules only install, run and route a service. Its settings are made
  in its web UI and written down in `docs/`.
- Packages come from nixpkgs where possible. Mac GUI apps are the exception:
  they come from Homebrew casks or the App Store and update themselves, and
  Home Manager still writes their config.
- Secrets never go in Nix files; modules reference the decrypted files by
  path.
- Everything about the owner (user name, git identity, time zone, home
  domain) is in `owner.nix`, so modules don't name a specific person.

## Caveats

- **One configured user.** Programs are installed for every account, but
  home settings (shell, git, app config) go only to the owner in `owner.nix`.
  Other accounts on the same machine run the programs with their own settings.
- **Platforms.** A module only works on the platforms its header names.
  Importing a macOS-only module (anything using Homebrew, for example) on
  NixOS fails to evaluate.
- **Homebrew is managed in full.** Each switch on a Mac uninstalls any formula
  or cask that isn't in the config, including ones installed by hand.
- **App settings are overwritten.** T3 Code, Hex, Tinycast and Vorssaint
  settings in the repo are written over the app's own on every switch. Run `just sync` first
  to keep changes made in the app.
- **Coding agents run without asking.** Claude Code is set to bypass its
  permission prompts and OpenCode allows every action, so both run commands
  and edit files without confirmation. Change their modules in `modules/cli/`
  if you want prompts.
- **Server app settings aren't in Nix.** Each service's own settings (folders,
  logins, connections between apps) are made in its web UI and live on the
  server, so they need setting again after a reinstall.
- **Tracked files only.** Flakes only see files git tracks, so `git add` new
  files before building.
- **Existing dotfiles are moved aside.** If Home Manager would overwrite a file
  it doesn't manage, it renames it to `<file>.hm-backup`.
- **Rolling nixpkgs.** Inputs follow `nixos-unstable`, nixpkgs' rolling
  branch, not a stable release like 26.05. Packages are newer, but
  `just update` can occasionally break a build or change how something
  behaves. Until you update, `flake.lock` keeps the versions that last worked.
- **The personal age key is required.** Without it, secrets can't be edited
  and Macs can't decrypt them. Keep a copy somewhere safe.

## Using this yourself

Fork the repo, put your details in `owner.nix`, make your own keys and
secrets, and copy `mercury`, `uranus` or `saturn` as a starting point for your machines.
[docs/forking.md](docs/forking.md) goes through each step.

## Layout

```text
.
├── flake.nix           inputs, hosts, checks, formatter
├── owner.nix           your user name, git identity, time zone and home domain
├── justfile            commands: switch, check, update, sync, ...
├── hosts/              one folder per machine: its module list and hardware
├── modules/
│   ├── base/           what every Mac, NixOS machine or server needs
│   ├── hardware/       drivers
│   ├── cli/            terminal tools and their config
│   ├── apps/           one module per app: installs and configures it
│   ├── mac/            macOS settings
│   └── services/       one module per saturn service
├── secrets/            sops-encrypted secrets
├── docs/               setup and maintenance guides
├── scripts/            new-Mac setup, app settings sync
└── assets/             icon, wallpapers
```

<details>
<summary>Every file</summary>

<br>

```text
.
├── flake.nix                          inputs, mkNixos / mkDarwin, hosts, checks, formatter
├── flake.lock                         pinned input versions
├── owner.nix                          user name, git name and email, signing key, time zone, home domain
├── justfile                           commands: switch, check, update, sync, ...
├── .sops.yaml                         which keys can decrypt secrets/
├── secrets/
│   ├── common.yaml                    secrets for every host
│   └── saturn.yaml                    saturn only: Cloudflare token, CLIProxyAPI management key
├── modules/
│   ├── base/
│   │   ├── shared.nix                 every host (required): owner and unfree options, sops, nix, fish
│   │   ├── fonts.nix                  every host: GeistMono Nerd Font
│   │   ├── darwin.nix                 every Mac: primary user, nix gc, sops key, Homebrew
│   │   ├── nixos.nix                  every NixOS host: boot, nix gc, user, Tailscale, base packages
│   │   └── server.nix                 headless servers: OpenSSH, keys only
│   ├── hardware/
│   │   └── nvidia.nix                 NVIDIA driver and PRIME offload
│   ├── cli/                           every host
│   │   ├── shell.nix                  fish, starship, zoxide, direnv, eza, neovim
│   │   ├── git.nix                    git, gh, SSH signing, GitHub SSH key
│   │   ├── dev.nix                    CLI tools, Node, Python, Bun, pnpm, PHP
│   │   ├── claude-code.nix            Claude Code and its settings
│   │   ├── claude-code-work.nix       `claude-work`, a separate Claude Code profile for a work account (mercury)
│   │   ├── opencode.nix               OpenCode and its settings
│   │   ├── grok-build.nix             Grok Build (`grok`) and its config
│   │   ├── antigravity-cli.nix        Antigravity CLI (`agy`)
│   │   └── wpf.nix                    wpf, local WordPress sites (from the wp-fast flake)
│   ├── mac/
│   │   ├── defaults.nix               Dock, trackpad, keyboard, menu bar, lock screen
│   │   ├── user.nix                   PATH, sops and age
│   │   ├── wallpaper.nix              desktop wallpaper
│   │   └── remote-access.nix          SSH and Screen Sharing on
│   ├── apps/                          installs one app each (nixpkgs, cask or App Store), with its config
│   │   ├── t3code-mac.nix             Mac: T3 Code Nightly (official cask)
│   │   ├── t3code-server.nix          headless NixOS: lets T3 Code's own server service run at boot
│   │   ├── t3code-linux.nix           NixOS desktop: T3 Code AppImage (not used yet)
│   │   ├── t3code-settings.nix        T3 Code settings, added by each of the three above
│   │   └── 1password-mac.nix, ardia-mac.nix, betterdisplay.nix, cmux.nix, ghostty-mac.nix,
│   │       grok-bot.nix, helium-browser-mac.nix, hex.nix, inputlock.nix, local-mac.nix,
│   │       obsidian-mac.nix, openbot-mac.nix, orbstack.nix, rex.nix, slack-mac.nix,
│   │       spotify-mac.nix, tablepro.nix, tailscale-app.nix, tinycast.nix, velja.nix, vorssaint.nix,
│   │       vscode-mac.nix, xcode.nix, zed-mac.nix, zoom-mac.nix (Mac only)
│   └── services/                      NixOS services, each at https://<name>.<domain>
│       ├── caddy.nix                  HTTPS reverse proxy on Tailscale; defines homeProxy.{domain,routes,pathRoutes}
│       ├── media.nix                  `media` group and media.dataDir (/data)
│       ├── jellyfin.nix, seerr.nix, sonarr.nix, radarr.nix, lidarr.nix, prowlarr.nix,
│       │   flaresolverr.nix, bazarr.nix, qbittorrent.nix, slskd.nix, soularr.nix
│       ├── homepage.nix, beszel.nix, beszel-agent.nix, scrutiny.nix
│       ├── cliproxyapi.nix            API proxy for OpenAI, Claude, Gemini, Codex and Grok subscriptions
│       ├── oh-my-cpa.nix              web console for CLIProxyAPI: request records, pricing, insights
│       └── openbot.nix                OpenBot server container, used from the OpenBot apps (no web UI)
├── hosts/
│   ├── mercury/default.nix            module list, hostname, state versions
│   ├── uranus/default.nix             module list, hostname, SSH keys, state versions
│   └── saturn/
│       ├── default.nix                module list, GTX 1060 overrides, data disk mounts, secrets
│       ├── hardware-configuration.nix generated with --no-filesystems
│       └── disko.nix                  SSD partition layout
├── docs/                              setup and maintenance guides
├── scripts/
│   ├── mac-setup.sh                   bootstraps a new Mac
│   └── sync-settings.py               `just sync`: copies app settings back into the repo
├── assets/                            icon, wallpapers
└── AGENTS.md                          rules for AI coding agents
```

</details>

## Docs

| Guide | Covers |
|---|---|
| [mercury](docs/mercury.md) | Setting up a new Mac, everyday commands, app settings, installing apps, permissions after updates, browse |
| [uranus](docs/uranus.md) | Setting up the headless iOS Mac, staying awake, SSH and Screen Sharing, reboots |
| [saturn](docs/saturn.md) | Hardware, everyday commands, services, storage, installing, NVIDIA, known issues |
| [Media setup](docs/saturn-media-setup.md) | Setting up each media app in its web UI |
| [Monitoring](docs/saturn-monitoring.md) | Homepage, Beszel and Scrutiny |
| [Secrets](docs/secrets.md) | sops keys, secret files, editing secrets |
| [Adding a host](docs/adding-a-host.md) | Adding a new machine |
| [Using this yourself](docs/forking.md) | Forking the repo and setting it up for your own machines |
| [AGENTS.md](AGENTS.md) | Rules for AI coding agents |

<br>

<div align="center">
<sub>NixOS logo from <a href="https://github.com/NixOS/branding">NixOS/branding</a> by Tim Cuthbertson, <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>.</sub>
</div>
