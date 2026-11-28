[← README](../README.md)

# Adding a host

[AGENTS.md](../AGENTS.md#adding-a-host) has the full checklist. In short:

1. Create `hosts/<name>/default.nix`:
   - In `imports`, list `../../modules/system/shared.nix`, the platform base
     (`nixos-base.nix` or `darwin-base.nix`) and any other system modules.
   - In `home-manager.users.${config.owner.username}.imports`, list the home
     modules: at least `shell.nix`, `git.nix` and `dev.nix`, plus
     `mac-user.nix` on a Mac. The host needs `{ config, ... }:` at the top
     for `config.owner.username`.
   - Set `system.stateVersion` and `home.stateVersion`.
   - On NixOS, add `hardware-configuration.nix` (from
     `nixos-generate-config --no-filesystems`) and `disko.nix` (with `device`
     set to the machine's `/dev/disk/by-id/...`).
   - On a Mac, set `nixpkgs.hostPlatform`.
2. Add the host to `flake.nix`, either
   `nixosConfigurations.<name> = mkNixos "<name>";` or
   `darwinConfigurations.<name> = mkDarwin "<name>";`. `nix flake check`,
   `just eval-all` and the `just` build commands pick it up automatically.
3. For a NixOS host, add its age key to `.sops.yaml` (see
   [Secrets](secrets.md#adding-a-hosts-key)). Macs use the personal key and
   need nothing here.

If Home Manager would overwrite an existing file in your home directory, it
renames the old file to `<file>.hm-backup` instead of failing.
