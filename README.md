<div align="center">

<img src="assets/icon.svg" width="120" alt="NixOS logomark">

# nixos-config

**One flake for every machine I own: a MacBook and a home server.**

[![NixOS unstable](https://img.shields.io/badge/NixOS-unstable-4D6FB7?style=flat-square&logo=nixos&logoColor=white)](https://nixos.org)
[![nix-darwin](https://img.shields.io/badge/nix--darwin-macOS-6D9BBC?style=flat-square&logo=apple&logoColor=white)](https://github.com/nix-darwin/nix-darwin)
[![Home Manager](https://img.shields.io/badge/Home_Manager-embedded-3E5993?style=flat-square&logo=nixos&logoColor=white)](https://github.com/nix-community/home-manager)
[![sops-nix](https://img.shields.io/badge/secrets-sops--nix-4D6FB7?style=flat-square&logo=gnuprivacyguard&logoColor=white)](https://github.com/Mic92/sops-nix)

[Hosts](#hosts) · [What's in it](#whats-in-it) · [Principles](#principles) · [Layout](#layout) · [Docs](#docs)

</div>

---

## Hosts

| | Host | Machine | Stack | Guide |
|:-:|---|---|---|---|
| 💻 | **`mercury`** | Apple Silicon MacBook | nix-darwin · Homebrew · Home Manager (`aarch64-darwin`) | [mercury.md](docs/mercury.md) |
| 🪐 | **`saturn`** | Headless home server, i7-8750H + GTX 1060 | NixOS · disko · Home Manager (`x86_64-linux`) | [saturn.md](docs/saturn.md) |

## What's in it

### 🐚 Everywhere

- **Shell:** fish with starship, zoxide, direnv and eza; neovim as the editor.
- **Git:** git and gh, with SSH commit signing from an encrypted key.
- **Languages:** Node (fnm), Python (uv), Bun, pnpm and PHP.
- **Coding agents:** Claude Code, OpenCode, Grok Build, Antigravity CLI and
  T3 Code, each with its settings pinned.

### 💻 mercury

- macOS preferences (Dock, trackpad, keyboard, menu bar, lock screen) and the
  wallpaper, applied without logging out.
- Every GUI app: Ghostty, 1Password, Raycast, OrbStack, VS Code, Obsidian,
  Slack, Spotify, Zoom and more, from nixpkgs, Homebrew casks or the App Store.

### 🪐 saturn

Headless NixOS with SSH, Tailscale and the NVIDIA driver. Every service gets its
own HTTPS address, `https://<name>.home.anandrajaram.dev`, reachable only over
Tailscale.

| | Services |
|---|---|
| 🎬 **Media** | Jellyfin, Seerr, Sonarr, Radarr, Lidarr, Prowlarr, Bazarr, qBittorrent, slskd, Soularr |
| 📈 **Monitoring** | Homepage (start page), Beszel (system and GPU history), Scrutiny (disk health) |
| 🤖 **AI** | CLIProxyAPI (one API endpoint for several AI subscriptions), a T3 Code server |

### 🔐 Secrets

Encrypted with sops in [`secrets/`](secrets), decrypted on the machine when the
config is applied. Nothing secret ever lands in the Nix store.

## Principles

> [!TIP]
> The short version: **a host is a shopping list of bricks.**

- 🧱 **Lego bricks.** Every file in `modules/` is one self-contained feature:
  an app, a service, a driver, a shell setup. Bricks never import each other.
  A host lists the bricks it wants, so adding a machine means picking rows
  from the catalog instead of untangling shared files.
- 🔎 **Explicit over magic.** Every import is a literal path you can grep. No
  directory loaders, and no `allowUnfree = true`: unfree packages are allowed
  by name, in the brick that needs them.
- 👯 **Apps come in pairs.** `modules/system/apps/<app>.nix` installs an app;
  `modules/home/apps/<app>.nix` configures it, if it has config. Either can
  change without touching the other.
- 🧩 **Bricks stay generic.** Bricks work on any host. Machine specifics
  (hardware, mounts, bus IDs, the domain) live in `hosts/<name>/default.nix`.
  Server bricks only install, run and route a service; its settings are made
  once in its web UI.
- ⚖️ **Declarative where it pays off.** Dotfiles, macOS preferences and the
  app settings I care about are pinned and reapplied on every switch.
  Sign-ins, permissions and UI-only setup are written down in [`docs/`](docs)
  instead.
- 📦 **nixpkgs first.** Homebrew and the App Store only fill the gaps on macOS.
- 🤫 **Nothing secret in the store.** Secrets stay encrypted in the repo and
  are referenced by path, never written into Nix files.
- 📌 **Rolling, but pinned.** Inputs track `nixos-unstable`, `flake.lock` pins
  them, and they're only updated on purpose.

## Layout

```text
.
├── flake.nix            inputs, mkNixos / mkDarwin, hosts, checks, formatter
├── justfile             every command: switch, check, update, sync, …
├── hosts/
│   ├── mercury/         the Mac's brick list
│   └── saturn/          the server's brick list, hardware overrides, disk mounts
├── modules/             the bricks; only hosts import them
│   ├── system/          NixOS / nix-darwin
│   │   ├── apps/        one brick per app: installs it
│   │   └── services/    one brick per server service, routed through Caddy
│   └── home/            Home Manager, for user altf4
│       └── apps/        app config, paired by name with system/apps/
├── secrets/             sops-encrypted: common.yaml, saturn.yaml
├── docs/                how-tos: setup, everyday use, troubleshooting
├── scripts/             fresh-Mac bootstrap, app settings sync
└── assets/              icon, wallpapers
```

<details>
<summary><b>Every brick, file by file</b></summary>

```text
modules/
├── system/
│   ├── shared.nix               every host (required): unfree list, sops, nix, timezone, fish
│   ├── fonts.nix                every host: GeistMono Nerd Font
│   ├── nixos-base.nix           every NixOS host: boot, nix gc, user, Tailscale, base packages
│   ├── server.nix               headless servers: OpenSSH, keys only
│   ├── nvidia.nix               NVIDIA driver + PRIME offload; defaults suit Turing and newer
│   ├── darwin-base.nix          every Mac: primary user, nix gc, sops key, Homebrew
│   ├── mac-defaults.nix         every Mac: Dock, trackpad, keyboard, menu bar, lock
│   ├── services/                NixOS: each one served at https://<name>.<homeProxy.domain>
│   │   ├── caddy.nix            HTTPS reverse proxy, Tailscale only; defines homeProxy.{domain,routes}
│   │   ├── media.nix            `media` group and media.dataDir (/data); the host mounts it
│   │   ├── jellyfin.nix, seerr.nix, sonarr.nix, radarr.nix, lidarr.nix, prowlarr.nix,
│   │   │   flaresolverr.nix, bazarr.nix, qbittorrent.nix, slskd.nix, soularr.nix
│   │   │                        media: play, request, find, download
│   │   ├── homepage.nix, beszel.nix, beszel-agent.nix, scrutiny.nix
│   │   │                        start page and monitoring
│   │   └── cliproxyapi.nix      OpenAI / Claude / Gemini / Codex / Grok API proxy for subscriptions
│   └── apps/                    one brick per app; installs it (nixpkgs, cask or App Store)
│       ├── t3code-cask.nix      Mac: T3 Code Nightly (official cask, updates itself)
│       ├── t3code-server.nix    headless NixOS: T3 Code server as a boot service
│       ├── t3code-appimage.nix  NixOS desktops: T3 Code AppImage (not used yet)
│       ├── grok-build.nix       every host: Grok Build CLI (`grok`)
│       ├── antigravity-cli.nix  every host: Antigravity CLI (`agy`)
│       ├── obsidian.nix, slack.nix, spotify.nix, zoom.nix
│       │                        cross-platform, used on the Mac
│       └── 1password.nix, betterdisplay.nix, cmux.nix, ghostty.nix, grok-bot.nix,
│           helium-browser.nix, hex.nix, local.nix, orbstack.nix, raycast.nix,
│           tablepro.nix, tailscale-app.nix, velja.nix, vorssaint.nix, vscode.nix
│                                Mac only
└── home/
    ├── shell.nix                every host: fish, starship, zoxide, direnv, eza, neovim
    ├── git.nix                  every host: git, gh, SSH signing, GitHub SSH key
    ├── dev.nix                  every host: CLI tools, Node (fnm), Python (uv), Bun, pnpm, PHP
    ├── claude-code.nix          every host: Claude Code and its settings.json
    ├── opencode.nix             every host: OpenCode and its settings
    ├── mac-user.nix             Mac: PATHs, sops / age, ~/Life folders
    ├── mac-wallpaper.nix        Mac: desktop wallpaper from assets/wallpapers
    └── apps/                    config only; the app comes from system/apps/<same name>
        ├── t3code.nix           every host: T3 Code settings
        ├── ghostty.nix          every host: Ghostty config
        ├── grok-build.nix       every host: Grok Build config
        ├── 1password.nix        Mac: SSH through the 1Password agent
        ├── orbstack.nix         Mac: OrbStack shell init and SSH config
        ├── cmux.nix             Mac: cmux config
        ├── hex.nix              Mac: Hex settings
        └── vorssaint.nix        Mac: Vorssaint settings

hosts/saturn/
├── default.nix                  brick list, GTX 1060 overrides, data disk mounts, secrets
├── hardware-configuration.nix   generated with --no-filesystems
└── disko.nix                    SSD partition layout (also provides fileSystems)
```

</details>

### Flake inputs

| Input | Tracks | Why |
|---|---|---|
| `nixpkgs` | `nixos-unstable` | Packages and NixOS modules, rolling |
| `home-manager` | `master` | User-level config |
| `nix-darwin` | `master` | macOS system config |
| `disko` | `master` | Declarative disk partitioning |
| `sops-nix` | `master` | Encrypted secrets |

Every input except `nixpkgs` follows our `nixpkgs`, so there's only one copy of it.

## Docs

| | Guide | Covers |
|:-:|---|---|
| 💻 | [mercury](docs/mercury.md) | Fresh Mac setup, everyday commands, syncing app settings, where apps come from, permissions after updates |
| 🪐 | [saturn](docs/saturn.md) | Hardware, everyday commands and rollbacks, services and HTTPS, the data disk, fresh install, NVIDIA, known issues |
| 🎬 | [saturn media setup](docs/saturn-media-setup.md) | One-time web UI setup for every media app, in order |
| 📈 | [saturn monitoring](docs/saturn-monitoring.md) | Homepage, Beszel and Scrutiny: what each shows, first-run setup |
| 🔐 | [Secrets](docs/secrets.md) | sops keys and files, editing secrets, adding a host's key |
| ➕ | [Adding a host](docs/adding-a-host.md) | Bringing a new machine into the flake |
| 🤖 | [AGENTS.md](AGENTS.md) | Rules, brick catalog and checklists for AI coding agents |

Day to day, it's two commands:

```bash
just switch-mercury   # apply the config (just switch-saturn on saturn)
just check            # make sure every host still evaluates
```

<div align="center">
<sub>NixOS logomark by Tim Cuthbertson and the NixOS project, unmodified from the official <a href="https://github.com/NixOS/branding">NixOS/branding</a> media kit, licensed <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>.</sub>
</div>
