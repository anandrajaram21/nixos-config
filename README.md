<div align="center">

<img src="assets/icon.svg" width="96" alt="NixOS logo">

<h1>nixos-config</h1>

<p>Nix configuration for my MacBook and home server.</p>

<p>
<a href="docs/mercury.md">mercury</a> ·
<a href="docs/saturn.md">saturn</a> ·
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

Both hosts use Home Manager for user config and
[sops-nix](https://github.com/Mic92/sops-nix) for secrets. Inputs track
`nixos-unstable` and are pinned in `flake.lock`.

## What's in it

| Area | Includes | Hosts |
|---|---|---|
| **Shell** | fish, starship, zoxide, direnv, eza, neovim | all |
| **Git** | git and gh, with SSH commit signing | all |
| **Languages** | Node (fnm), Python (uv), Bun, pnpm, PHP | all |
| **Coding agents** | Claude Code, OpenCode, Grok Build, Antigravity CLI, T3 Code | all |
| **macOS** | Dock, trackpad, keyboard, menu bar and lock screen settings; wallpaper | mercury |
| **Apps** | Ghostty, 1Password, Raycast, OrbStack, VS Code, Obsidian, Slack, Spotify, Zoom and others | mercury |

### saturn services

Each one is served at `https://<name>.home.anandrajaram.dev`, reachable only
over Tailscale.

| Group | Services |
|---|---|
| **Media** | Jellyfin, Seerr, Sonarr, Radarr, Lidarr, Prowlarr, Bazarr, qBittorrent, slskd, Soularr |
| **Monitoring** | Homepage, Beszel, Scrutiny |
| **Other** | CLIProxyAPI, T3 Code server |

## How it's organised

- Each file in `modules/` sets up one thing: an app, a service, a driver or
  the shell. Modules don't import each other.
- Each host's `hosts/<name>/default.nix` lists the modules it uses, plus
  anything specific to that machine (hardware, mounts, bus IDs, the domain).
- Every import is a plain path. There are no directory loaders.
- An app has up to two modules: `modules/system/apps/<app>.nix` installs it,
  and `modules/home/apps/<app>.nix` holds its config, if it has any.
- Unfree packages are allowed by name, in the module that needs them.
- Server modules only install, run and route a service. Its settings are made
  in its web UI and written down in `docs/`.
- Packages come from nixpkgs where possible. Homebrew and the App Store are
  only used for Mac apps nixpkgs doesn't cover.
- Secrets never go in Nix files; modules reference the decrypted files by
  path.
- Everything about the owner (user name, git identity, time zone) is in
  `owner.nix`, so modules don't name a specific person.

## Using this yourself

Fork the repo, put your details in `owner.nix`, make your own keys and
secrets, and copy `mercury` or `saturn` as a starting point for your machines.
[docs/forking.md](docs/forking.md) goes through each step.

## Layout

```text
.
├── flake.nix           inputs, hosts, checks, formatter
├── owner.nix           your user name, git identity and time zone
├── justfile            commands: switch, check, update, sync, ...
├── hosts/              one folder per machine: its module list and hardware
├── modules/
│   ├── system/         NixOS and nix-darwin modules
│   │   ├── apps/       one module per app, installs it
│   │   └── services/   one module per saturn service
│   └── home/           Home Manager modules
│       └── apps/       app config, paired by name with system/apps/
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
├── owner.nix                          user name, git name and email, signing key, time zone
├── justfile                           commands: switch, check, update, sync, ...
├── .sops.yaml                         which keys can decrypt secrets/
├── secrets/
│   ├── common.yaml                    secrets for every host
│   └── saturn.yaml                    saturn only: Cloudflare token, CLIProxyAPI management key
├── modules/
│   ├── system/
│   │   ├── shared.nix                 every host (required): owner and unfree options, sops, nix, fish
│   │   ├── fonts.nix                  every host: GeistMono Nerd Font
│   │   ├── nixos-base.nix             every NixOS host: boot, nix gc, user, Tailscale, base packages
│   │   ├── server.nix                 headless servers: OpenSSH, keys only
│   │   ├── nvidia.nix                 NVIDIA driver and PRIME offload
│   │   ├── darwin-base.nix            every Mac: primary user, nix gc, sops key, Homebrew
│   │   ├── mac-defaults.nix           every Mac: Dock, trackpad, keyboard, menu bar, lock
│   │   ├── services/                  NixOS services, each at https://<name>.<domain>
│   │   │   ├── caddy.nix              HTTPS reverse proxy on Tailscale; defines homeProxy.{domain,routes}
│   │   │   ├── media.nix              `media` group and media.dataDir (/data)
│   │   │   ├── jellyfin.nix, seerr.nix, sonarr.nix, radarr.nix, lidarr.nix, prowlarr.nix,
│   │   │   │   flaresolverr.nix, bazarr.nix, qbittorrent.nix, slskd.nix, soularr.nix
│   │   │   ├── homepage.nix, beszel.nix, beszel-agent.nix, scrutiny.nix
│   │   │   └── cliproxyapi.nix        API proxy for OpenAI, Claude, Gemini, Codex and Grok subscriptions
│   │   └── apps/                      installs one app each (nixpkgs, cask or App Store)
│   │       ├── t3code-cask.nix        Mac: T3 Code Nightly (official cask)
│   │       ├── t3code-server.nix      headless NixOS: T3 Code server as a boot service
│   │       ├── t3code-appimage.nix    NixOS desktop: T3 Code AppImage (not used yet)
│   │       ├── grok-build.nix         every host: Grok Build (`grok`)
│   │       ├── antigravity-cli.nix    every host: Antigravity CLI (`agy`)
│   │       ├── obsidian.nix, slack.nix, spotify.nix, zoom.nix
│   │       └── 1password.nix, betterdisplay.nix, cmux.nix, ghostty.nix, grok-bot.nix,
│   │           helium-browser.nix, hex.nix, local.nix, orbstack.nix, raycast.nix,
│   │           tablepro.nix, tailscale-app.nix, velja.nix, vorssaint.nix, vscode.nix (Mac only)
│   └── home/
│       ├── shell.nix                  every host: fish, starship, zoxide, direnv, eza, neovim
│       ├── git.nix                    every host: git, gh, SSH signing, GitHub SSH key
│       ├── dev.nix                    every host: CLI tools, Node, Python, Bun, pnpm, PHP
│       ├── claude-code.nix            every host: Claude Code and its settings
│       ├── opencode.nix               every host: OpenCode and its settings
│       ├── mac-user.nix               Mac: PATH, sops and age
│       ├── mac-wallpaper.nix          Mac: desktop wallpaper
│       └── apps/                      app config; the app comes from system/apps/<same name>
│           ├── t3code.nix             every host
│           ├── ghostty.nix            every host
│           ├── grok-build.nix         every host
│           └── 1password.nix, orbstack.nix, cmux.nix, hex.nix, vorssaint.nix (Mac only)
├── hosts/
│   ├── mercury/default.nix            module list, hostname, state versions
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
| [mercury](docs/mercury.md) | Setting up a new Mac, everyday commands, app settings, installing apps, permissions after updates |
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
