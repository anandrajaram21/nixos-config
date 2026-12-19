# AGENTS.md

Guidance for AI coding agents working in this repo (`CLAUDE.md` is a symlink
to this file). `README.md` says what the config contains and how it's
organised, `docs/` holds the how-tos, and this file holds the rules.

## Before you start

- Find the hosts in `flake.nix` (`nixosConfigurations`,
  `darwinConfigurations`).
- Before changing or running anything for a host, read its guide,
  `docs/<host>.md`. It lists the host's hardware, how to reach it, and any
  disks, files or actions that must not be touched. Those rules are as
  binding as the hard rules below.
- To see every module and which hosts use it, read the header lines:
  `grep -r '^# Scope' modules`.
- Inputs track `nixos-unstable` and are pinned in `flake.lock`. Don't update
  them unless a build is broken.

## Architecture

```text
flake.nix                      mkNixos / mkDarwin: input modules + embedded Home Manager + owner.nix + ./hosts/<name>
owner.nix                      the owner's user name, git identity, signing key, time zone and home domain
hosts/<name>/default.nix       the modules this host uses, plus hardware and host-only settings
modules/base/                  what every host of a kind needs: shared.nix (all), darwin.nix, nixos.nix, server.nix
modules/hardware/              drivers (nvidia.nix)
modules/cli/                   terminal tools and their config, for every platform
modules/apps/                  one module per app: installs it (nixpkgs, Homebrew cask, App Store) and configures it
modules/mac/                   macOS settings for the primary user
modules/services/              one module per server service: NixOS ones served through Caddy, `-mac` ones as launchd daemons
```

Rules:

- **Modules are standalone.** Each file in `modules/` sets up one thing and
  never imports another module. Only `hosts/<name>/default.nix` imports
  modules, and it lists each one explicitly. The one shared piece is
  `apps/t3code-settings.nix`: a Home Manager module that each T3 Code
  installer adds to the owner's Home Manager imports. Hosts don't import it.
- **One feature, one module, one import.** A module installs its feature at
  the system level and configures it for the user in the same file, so a
  host imports it once. Programs go in `environment.systemPackages`, so every
  account can run them; never in `home.packages`. Settings go in the owner's
  Home Manager block. A Home Manager `programs.*` module may also add its
  package to the owner's profile; that's fine. A module can only be imported
  on the platforms its header names (Homebrew options, for example, only
  exist on macOS).
- **Services register their own route.** `services/caddy.nix` defines
  `homeProxy.domain` (set by the host, usually to `owner.homeDomain`) and
  `homeProxy.routes`. Each service module sets
  `homeProxy.routes.<name> = <port>;` and is served at
  `https://<name>.<domain>` over Tailscale. Media services use
  `config.media.dataDir` and the `media` group from `services/media.nix`, and
  set `RequiresMountsFor` on the data directory. Service modules only install,
  run and route a service; its settings are made in its web UI and written
  down in `docs/`, so the module works on any host.
- **No auto-imports.** No `builtins.readDir`, `listFilesRecursive` or
  directory loaders. Every import is a literal path.
- **Home Manager parts go to the owner.** Every module is a NixOS /
  nix-darwin module. Its per-user part (dotfiles, `programs.*`,
  `home.activation`) is a Home Manager module in
  `home-manager.users.${config.owner.username} = { lib, osConfig, ... }: { ... };`,
  so it applies only to the owner, never to other accounts. Write it as a
  function when it needs `lib.hm`; system options are read through
  `osConfig`. Don't use `home-manager.sharedModules`: it applies to every
  user on the machine. Home Manager is
  embedded (`useGlobalPkgs`, `useUserPackages`); there are no
  `homeConfigurations`. A host's own `home-manager.users.<user>` block only
  holds `home.stateVersion` and that host's personal settings.
- **Platform suffixes.** If a module only works on one platform but the app
  also runs on the other, name it `<app>-mac.nix` or `<app>-linux.nix`, so
  the other platform's module can sit next to it (`t3code-mac.nix`,
  `t3code-linux.nix`). Apps that only exist on one platform keep plain names.
- **Settings that `just sync` edits** (`<app>Settings = { ... };`) stay in the
  module's top-level `let`, indented two spaces, where
  `scripts/sync-settings.py` looks for them.
- **`modules/base/shared.nix` is required on every host.** It defines the
  `owner` and `allowedUnfreePackages` options, and may only use options that
  exist on both NixOS and nix-darwin. sops-nix is wired per platform in
  `flake.nix`.
- **Owner details come from `owner.nix`.** Modules read
  `config.owner.username`, `.fullName`, `.email`, `.sshSigningKey`,
  `.timeZone` and `.homeDomain` (`osConfig.owner.*` in Home Manager). Never
  hardcode a user name, home path, email or domain in a module or host.
- **Host specifics stay in the host.** Bus IDs, driver versions, mounts,
  hostnames and state versions go in `hosts/<name>/default.nix`, and so do
  the settings that use the owner's domain (`homeProxy.domain`, `cliproxy.url`),
  and the owner's personal preferences that a module shouldn't force on
  every host that imports it.
- **Headers.** Every `.nix` file except `hardware-configuration.nix` starts
  with `# Scope: <what it does> (<platform>) | Used by: <hosts>` (or
  `| Host: <host>`), where the platform is `macOS`, `NixOS` or
  `every platform`.
  Update `Used by` whenever a host starts or stops importing a module.
- **Unfree packages** are allowed by name only: add them to
  `allowedUnfreePackages` in the module that uses them. Never set
  `nixpkgs.config.allowUnfree*`.
- **Defaults.** Use `lib.mkDefault` for values a host might reasonably
  override.

## Where to put new things

- Fits what an existing module already does (see its header)? Add it there.
- A GUI app: add `modules/apps/<app>.nix` that installs it and holds its
  config, and import it from each host that wants the app. On macOS, install
  GUI apps as Homebrew casks (or from the App Store), not from nixpkgs. A
  terminal tool for every platform goes in `modules/cli/` the same way.
- A new feature (an app with its config, a service, a driver): make a new
  module and import it from each host that wants it. Prefer one module per
  feature over growing a catch-all.
- Prefer modules that work on every platform. Put platform-only parts in a
  separate module instead of branching on the platform inside one.
- A server service: add `modules/services/<name>.nix` with its
  `homeProxy.routes` entry, and import it from the host.
- Hardware, mounts, keys, bus IDs, hostnames and settings for one host only:
  `hosts/<name>/default.nix`.
- A fact about the owner that every host shares: a new `owner.*` option in
  `modules/base/shared.nix`, set in `owner.nix`.
- Secrets: `secrets/*.yaml` via sops, referenced as
  `config.sops.secrets.<name>.path`.
- Anything Nix can't do (sign-ins, settings made in an app, permissions):
  the host's guide, `docs/<host>.md`.
- Before moving a Mac command-line package to nixpkgs, check that
  cache.nixos.org has it for `aarch64-darwin`.

## Docs

- New how-tos go in `docs/` and get a row in the README's Docs table.
- The README is an overview (what's in it, how it's organised, layout), with
  no step-by-step instructions.
- When adding or removing apps, services or hosts, update the README's
  "What's in it" and file list, and the docs.
- Write plainly: no emoji, badges or marketing tone. Use a `> [!CAUTION]`
  alert only for steps that can lose data.
- When a change adds something a forker has to replace (an `owner` field, a
  secret, a personal setting), update `docs/forking.md`.
- Keep this file generic. Facts about a specific machine (hardware, IPs,
  disks, access, workarounds) go in `docs/<host>.md`, not here.

## Adding a host

1. `mkdir hosts/<name>`. For NixOS, generate `hardware-configuration.nix`
   with `nixos-generate-config --no-filesystems`, and write `disko.nix` with
   the machine's `/dev/disk/by-id/...` path.
2. Write `hosts/<name>/default.nix` with a header. In `imports`, list
   `../../modules/base/shared.nix`, the platform base (`base/nixos.nix` or
   `base/darwin.nix`), at least `cli/shell.nix`, `cli/git.nix` and
   `cli/dev.nix`, and any other modules (plus `./hardware-configuration.nix`
   and `./disko.nix` on NixOS). Set `networking.hostName` (the machine's
   hostname; the `just` commands build the host that matches it),
   `system.stateVersion`, and
   `home-manager.users.${config.owner.username}.home.stateVersion`.
3. NVIDIA: `hardware/nvidia.nix` defaults to the open modules and the `stable` driver,
   which suit Turing and newer GPUs. Set the PRIME bus IDs in the host; older
   GPUs also need driver overrides there.
4. In `flake.nix`, add `nixosConfigurations.<name> = mkNixos "<name>";` or
   `darwinConfigurations.<name> = mkDarwin "<name>";`. The checks and `just`
   commands find it from there.
5. For NixOS, add the host's age key to `.sops.yaml` and run
   `sops updatekeys` (see `docs/secrets.md`).
6. Update the `Used by` headers of every module the host imports, the
   README, and add `docs/<name>.md`.
7. `git add` the new files, then run the checks below.

## Checks (after every edit)

```bash
git add -A        # flakes only see tracked files
just fmt          # nix fmt
just check        # nix flake check --no-build --all-systems
just eval-all     # every host's drvPath, from either OS
```

On the host itself, also build it without switching: `just build`.

For a pure refactor, compare `just eval-all` output before and after; it
shouldn't change. Moving definitions between files or reordering imports can
reorder merged lists (packages, shell init, Brewfile lines), which changes
drvPaths without changing behaviour. If that happens, compare the evaluated
option values with ordering ignored.

## Hard rules

- **Follow the host's guide.** Anything `docs/<host>.md` says not to touch
  (data disks, mounts, files), don't touch.
- **Don't apply configs unasked.** Don't run `switch`, `darwin-rebuild` or
  `nixos-rebuild switch` on any machine, or change its Homebrew setup, unless
  the owner asks.
- **disko is destructive.** `--mode destroy,format,mount` (or `disko` /
  `disko-install`) erases every disk in that host's `disko.nix`. Only run it
  when the owner asks for a reinstall. To mount an existing install, use
  `--mode mount`.
- **Never edit `hardware-configuration.nix` or `disko.nix`** unless asked.
  `hardware-configuration.nix` is generated with `--no-filesystems` because
  disko provides `fileSystems`.
- **Never add a disk to `disko.nix`** that isn't meant to be erased.
- **No plaintext secrets in Nix files.** Everything in the config ends up in
  the world-readable `/nix/store`. Put secrets in `secrets/` with sops and
  reference them by path. Public keys are fine.
- **Don't change `system.stateVersion` or `home.stateVersion`** once a host
  is installed. They record the install release, not the running version.
- **Commits:** small and focused, with a short summary line and a body that
  explains why. Keep code comments minimal: only safety warnings and
  non-obvious hardware workarounds, in one line.

## Working on remote hosts

- `sudo` usually needs a password. Run commands that need root
  interactively, or ask the owner.
- The login shell is fish, so wrap POSIX shell snippets in `bash -c`.
- Run long jobs over SSH (installs, big builds) under `systemd-run` with
  output to a log file, so a dropped connection doesn't kill them.
