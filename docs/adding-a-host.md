[← README](../README.md)

# ➕ Adding a host

Bringing a new machine into the flake takes three steps. The full checklist,
including which docs to update, is in [AGENTS.md](../AGENTS.md#adding-a-host-eg-venus).

## 1. Write the host

Create `hosts/<name>/default.nix`. It's the machine's shopping list of bricks,
picked from the [brick catalog](../AGENTS.md#brick-catalog):

- **System bricks** in `imports`: `../../modules/system/shared.nix`, the
  platform base (`nixos-base.nix` or `darwin-base.nix`), then anything else.
- **Home bricks** in `home-manager.users.altf4.imports`: at least
  `shell.nix`, `git.nix` and `dev.nix`, plus `mac-user.nix` on a Mac.
- **State versions:** set `system.stateVersion` and `home.stateVersion`.

Then, by platform:

| NixOS | macOS |
|---|---|
| Add `hardware-configuration.nix`, from `nixos-generate-config --no-filesystems` | Set `nixpkgs.hostPlatform` |
| Add `disko.nix`, with `device` pointing at that machine's `/dev/disk/by-id/...` | |

## 2. Register it in the flake

Add one line to `flake.nix`:

```nix
nixosConfigurations.<name> = mkNixos "<name>";    # or
darwinConfigurations.<name> = mkDarwin "<name>";
```

`nix flake check` picks it up automatically. Also add it to `eval-all` in the
`justfile`.

## 3. Give it the secrets

For a NixOS host, add its age key to `.sops.yaml` and re-encrypt (see
[Adding a host's key](secrets.md#adding-a-hosts-key)). Macs use the personal
`altf4` key, so they need nothing here.

> [!TIP]
> If Home Manager would overwrite a file already in your home directory, it
> moves the old one aside to `<file>.hm-backup` instead of failing.
