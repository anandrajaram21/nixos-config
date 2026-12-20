<div align="center">

<img src="assets/icon.svg" width="96" alt="NixOS logo">

<h1>nixos-config</h1>

<p>Nix configuration for my MacBooks.</p>

<p>
<a href="docs/mercury.md">mercury</a> ·
<a href="docs/uranus.md">uranus</a> ·
<a href="docs/secrets.md">secrets</a> ·
<a href="docs/adding-a-host.md">adding a host</a> ·
<a href="docs/forking.md">forking</a>
</p>

</div>

<br>

## Hosts

| Host | Machine | Role |
|---|---|---|
| **mercury** | Apple Silicon MacBook | Daily driver |
| **uranus** | Apple Silicon MacBook, lid closed | Remote iOS builds for T3 Code, CLIProxyAPI |

Both run nix-darwin with Home Manager, Homebrew and
[sops-nix](https://github.com/Mic92/sops-nix).

## What's in it

| Area | Includes |
|---|---|
| **Shell** | fish, starship, zoxide, direnv, eza, neovim |
| **Dev** | git, gh, Node, Python, Bun, pnpm, PHP |
| **Coding agents** | Claude Code, OpenCode, Antigravity CLI, T3 Code |
| **macOS** | Dock, trackpad, keyboard, menu bar, wallpaper |
| **AI proxy** | CLIProxyAPI and Oh My CPA on uranus, over Tailscale |
| **Apps** | Helium, Ghostty, Rex, 1Password, VS Code, Zed, OrbStack, OpenBot and others |

## Commands

```bash
just switch     # build and activate this machine's host
just update     # update flake inputs
just sync       # pull app settings changed in their UIs back into the repo
just check      # evaluate every host
```

## Layout

```text
.
├── flake.nix       inputs and hosts
├── owner.nix       user name, git identity, time zone, home domain
├── hosts/          one folder per machine
├── modules/
│   ├── base/       base for every host
│   ├── cli/        terminal tools
│   ├── apps/       one module per app
│   ├── mac/        macOS settings
│   ├── services/   server services behind Caddy
│   └── hardware/   drivers
├── secrets/        sops-encrypted secrets
└── scripts/        new-Mac setup, settings sync
```

> [!NOTE]
> Each switch uninstalls Homebrew packages not in the config, and app
> settings in the repo overwrite the app's own. Run `just sync` first to
> keep changes made in an app. Claude Code and OpenCode run without
> permission prompts.

<br>

<div align="center">
<sub>NixOS logo from <a href="https://github.com/NixOS/branding">NixOS/branding</a> by Tim Cuthbertson, <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>.</sub>
</div>
