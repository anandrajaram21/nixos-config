# Adding a host

1. Create `hosts/<name>/default.nix`. Import `base/shared.nix`, the platform
   base (`base/darwin.nix` or `base/nixos.nix`), `cli/shell.nix`,
   `cli/git.nix`, `cli/dev.nix` (plus `mac/user.nix` on a Mac) and any other
   modules. Set `networking.hostName`, `system.stateVersion` and
   `home-manager.users.${config.owner.username}.home.stateVersion`.
2. NixOS only: add `hardware-configuration.nix`
   (`nixos-generate-config --no-filesystems`) and `disko.nix`.
3. Add `darwinConfigurations.<name> = mkDarwin "<name>";` or
   `nixosConfigurations.<name> = mkNixos "<name>";` to `flake.nix`.
4. NixOS only: add the host's age key to `.sops.yaml` (see
   [Secrets](secrets.md)).
5. `git add`, then `just fmt && just check && just eval-all`.
