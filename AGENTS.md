# AGENTS.md

Rules for coding agents in this repo. `CLAUDE.md` is a symlink to this file.

## Before you start

- Hosts are listed in `flake.nix`. Read `docs/<host>.md` before touching a
  host; anything it says not to touch is off limits.
- Don't update `flake.lock` unless a build is broken.

## Structure

- Each file in `modules/` sets up one thing and never imports another
  module. Only `hosts/<name>/default.nix` imports modules, by literal path.
  No directory loaders. The exception is `apps/t3code-settings.nix`, which
  the T3 Code modules add to the owner's Home Manager imports.
- A module installs its feature and configures it in the same file.
  Programs go in `environment.systemPackages`, never `home.packages`.
  Per-user config goes in
  `home-manager.users.${config.owner.username} = { lib, osConfig, ... }: { ... };`.
  Never use `home-manager.sharedModules`.
- Name platform-only modules `<app>-mac.nix` / `<app>-linux.nix` when the
  app runs on both platforms.
- On macOS, GUI apps are Homebrew casks or App Store apps. CLI tools come
  from nixpkgs; check cache.nixos.org has them for `aarch64-darwin`.
- Services set `homeProxy.routes.<name> = <port>;` and are served at
  `https://<name>.<domain>`. Their settings live in the web UI, not Nix.
- `<app>Settings = { ... };` blocks that `just sync` edits stay in the
  module's top-level `let`, indented two spaces.
- `modules/base/shared.nix` is required on every host and may only use
  options that exist on both NixOS and nix-darwin.
- Read owner details from `config.owner.*` (`osConfig.owner.*` in Home
  Manager). Never hardcode a user name, home path, email or domain.
- Host-specific values (hardware, mounts, hostnames, state versions, domain
  settings, personal preferences) go in the host file.
- Allow unfree packages by name via `allowedUnfreePackages` in the module
  that uses them. Never set `nixpkgs.config.allowUnfree*`.
- Use `lib.mkDefault` for values a host may override.
- Secrets go in `secrets/*.yaml` via sops, referenced by path.
- Keep comments to non-obvious workarounds and safety warnings, one line
  each. No file headers.

## Docs

Keep docs minimal: README is an overview, `docs/` holds how-tos. Update them
when adding or removing hosts, apps or services. No emoji or marketing tone.

## Checks

```bash
git add -A
just fmt
just check
just eval-all
```

On the host itself, also run `just build`. For a pure refactor,
`just eval-all` output shouldn't change.

## Hard rules

- Don't run `switch`, `darwin-rebuild`, `nixos-rebuild switch` or change
  Homebrew on any machine unless asked.
- Never run disko in destroy/format mode or edit `disko.nix` /
  `hardware-configuration.nix` unless asked.
- No plaintext secrets in Nix files.
- Never change `system.stateVersion` or `home.stateVersion` on an installed
  host.
- Small, focused commits with a body explaining why.
- On remote hosts: `sudo` needs a password, the login shell is fish (wrap
  POSIX snippets in `bash -c`), and long jobs run under `systemd-run`.
- On Macs, `darwin-rebuild` runs under `sudo` without a password
  (`modules/mac/user.nix`), so `just switch` doesn't need one when asked.
