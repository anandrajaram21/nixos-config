# List recipes
default:
    @just --list

# Evaluate every host for every platform (no builds)
check:
    nix flake check --no-build --all-systems

# Print every host's system drvPath; works from either OS
eval-all:
    #!/usr/bin/env bash
    set -euo pipefail
    for kind in darwinConfigurations nixosConfigurations; do
      for h in $(nix eval --raw ".#$kind" --apply 'c: toString (builtins.attrNames c)'); do
        echo "$h $(nix eval --raw ".#$kind.$h.config.system.build.toplevel.drvPath")"
      done
    done

# The host to build: this machine's hostname, unless given (just switch uranus)
host := `hostname -s`
rebuild := if os() == "macos" { "/run/current-system/sw/bin/darwin-rebuild" } else { "nixos-rebuild" }

# Build a host without activating it
build name=host:
    {{rebuild}} build --flake .#{{name}}

# Build and activate a host
switch name=host:
    sudo {{rebuild}} switch --flake .#{{name}}

# Roll back to the previous generation
rollback:
    sudo {{rebuild}} switch --rollback

# Show what building a NixOS host would fetch or build, without building
dry-build name=host:
    nixos-rebuild dry-build --flake .#{{name}}

# Build a NixOS host and use it from the next boot, without activating now
boot name=host:
    sudo nixos-rebuild boot --flake .#{{name}}

# Delete generations and store paths older than 30 days (also runs weekly)
gc:
    sudo nix-collect-garbage --delete-older-than 30d

# Copy apps' UI settings into modules/apps (all apps, or some: just sync hex)
sync *apps:
    python3 -IB scripts/sync-settings.py {{apps}}
    nix fmt
    git diff --stat -- modules/apps

# Format every .nix file with the flake's formatter (nixfmt-tree)
fmt:
    nix fmt

# Update all flake inputs
update:
    nix flake update

