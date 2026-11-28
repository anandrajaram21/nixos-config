<img src="assets/icon.svg" width="80" alt="NixOS logo">

# nixos-config

Nix configuration for my machines, using flakes,
[Home Manager](https://github.com/nix-community/home-manager),
[nix-darwin](https://github.com/nix-darwin/nix-darwin),
[disko](https://github.com/nix-community/disko) and
[sops-nix](https://github.com/Mic92/sops-nix).

| Host | Machine | Platform | Guide |
|---|---|---|---|
| `mercury` | Apple Silicon MacBook | macOS with nix-darwin, `aarch64-darwin` | [docs/mercury.md](docs/mercury.md) |
| `saturn` | Headless home server (i7-8750H, GTX 1060) | NixOS, `x86_64-linux` | [docs/saturn.md](docs/saturn.md) |

## What's in it

**Every host**

- fish with starship, zoxide, direnv and eza; neovim
- git and gh, with SSH commit signing
- Node (fnm), Python (uv), Bun, pnpm, PHP
- Claude Code, OpenCode, Grok Build, Antigravity CLI and T3 Code, with their
  settings

**mercury**

- macOS settings: Dock, trackpad, keyboard, menu bar, lock screen, wallpaper
- GUI apps (Ghostty, 1Password, Raycast, OrbStack, VS Code, Obsidian, Slack,
  Spotify, Zoom and others) from nixpkgs, Homebrew casks or the App Store

**saturn**

- SSH, Tailscale and the NVIDIA driver
- Media: Jellyfin, Seerr, Sonarr, Radarr, Lidarr, Prowlarr, Bazarr,
  qBittorrent, slskd and Soularr
- Monitoring: Homepage, Beszel and Scrutiny
- CLIProxyAPI and a T3 Code server

Each saturn service is served at `https://<name>.home.anandrajaram.dev`,
reachable only over Tailscale.

Secrets are encrypted with sops in `secrets/` and decrypted on each machine.

## How it's organised

- Each file in `modules/` sets up one thing: an app, a service, a driver or
  the shell. Modules don't import each other.
- Each host's `hosts/<name>/default.nix` lists the modules it uses, plus
  anything specific to that machine (hardware, mounts, bus IDs, the domain).
- Every import is a plain path. There are no directory loaders.
- An app has up to two modules: `modules/system/apps/<app>.nix` installs it,
  and `modules/home/apps/<app>.nix` holds its config, if it has any.
- Unfree packages are allowed by name, in the module that needs them. There's
  no global `allowUnfree`.
- Server modules only install, run and route a service. The service's own
  settings are made in its web UI and written down in `docs/`.
- Packages come from nixpkgs where possible. Homebrew and the App Store are
  only used for Mac apps nixpkgs doesn't cover.
- Secrets never go in Nix files; modules reference the decrypted files by
  path.
- Inputs track `nixos-unstable` and are pinned in `flake.lock`. They're only
  updated on purpose.

## Layout

```text
.
├── flake.nix                          inputs, mkNixos / mkDarwin, hosts, checks, formatter
├── flake.lock                         pinned input versions
├── justfile                           commands: switch, check, update, sync, ...
├── .sops.yaml                         which keys can decrypt secrets/
├── secrets/
│   ├── common.yaml                    secrets for every host
│   └── saturn.yaml                    saturn only: Cloudflare token, CLIProxyAPI management key
├── modules/
│   ├── system/
│   │   ├── shared.nix                 every host (required): unfree list, sops, nix, timezone, fish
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
│       ├── mac-user.nix               Mac: PATH, sops and age, ~/Life folders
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
└── AGENTS.md                          rules and module list for AI coding agents
```

| Input | Tracks |
|---|---|
| `nixpkgs` | `nixos-unstable` |
| `home-manager` | `master` |
| `nix-darwin` | `master` |
| `disko` | `master` |
| `sops-nix` | `master` |

All inputs use the same `nixpkgs`.

## Docs

| Guide | Covers |
|---|---|
| [mercury](docs/mercury.md) | Setting up a new Mac, everyday commands, app settings, installing apps, permissions after updates |
| [saturn](docs/saturn.md) | Hardware, everyday commands, services, storage, installing, NVIDIA, known issues |
| [Media setup](docs/saturn-media-setup.md) | Setting up each media app in its web UI |
| [Monitoring](docs/saturn-monitoring.md) | Homepage, Beszel and Scrutiny |
| [Secrets](docs/secrets.md) | sops keys, secret files, editing secrets |
| [Adding a host](docs/adding-a-host.md) | Adding a new machine |
| [AGENTS.md](AGENTS.md) | Rules for AI coding agents |

The NixOS logo is from [NixOS/branding](https://github.com/NixOS/branding), by
Tim Cuthbertson, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
