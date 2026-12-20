# nixos-config

Nix flake for my Macs: nix-darwin, Home Manager, Homebrew and sops-nix.

| Host | Role |
|---|---|
| mercury | MacBook, daily driver |
| uranus | Headless MacBook: remote iOS builds for T3 Code, CLIProxyAPI |

## Layout

```text
flake.nix         inputs and hosts
owner.nix         user name, git identity, time zone, home domain
justfile          commands (`just` lists them)
hosts/<name>/     the modules a host imports, plus host-only settings
modules/base/     base for every host, Mac, NixOS machine or server
modules/cli/      terminal tools
modules/apps/     one module per app
modules/mac/      macOS settings
modules/services/ server services, served through Caddy over Tailscale
modules/hardware/ drivers
secrets/          sops-encrypted secrets
scripts/          new-Mac setup, app settings sync
```

Each module sets up one thing and is imported explicitly by the hosts that
want it. The NixOS modules aren't used by any host right now.

## Commands

```bash
just switch     # build and activate this machine's host
just update     # update flake inputs
just sync       # copy app settings changed in their UIs back into the repo
just check      # evaluate every host
```

## Notes

- Each switch uninstalls Homebrew packages that aren't in the config.
- App settings kept in the repo overwrite the app's own on every switch.
  Run `just sync` first to keep changes made in the app.
- Claude Code and OpenCode are set to run without permission prompts.

## Docs

- [mercury](docs/mercury.md)
- [uranus](docs/uranus.md)
- [Secrets](docs/secrets.md)
- [Adding a host](docs/adding-a-host.md)
- [Forking](docs/forking.md)
- [AGENTS.md](AGENTS.md): rules for coding agents
