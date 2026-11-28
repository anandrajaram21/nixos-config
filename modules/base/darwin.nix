# Scope: Base for any Mac: primary user, Nix gc, sops key, Homebrew (macOS) | Used by: mercury
{ config, pkgs, ... }:

let
  user = config.owner.username;
in

{
  system.primaryUser = user;
  users.users.${user}.home = "/Users/${user}";
  environment.shells = [ pkgs.fish ];

  nix.settings.trusted-users = [ "@admin" ];
  nix.gc = {
    automatic = true;
    interval = {
      Weekday = 0;
      Hour = 3;
      Minute = 0;
    };
    options = "--delete-older-than 30d";
  };

  sops.age.keyFile = "/Users/${user}/Library/Application Support/sops/age/keys.txt";

  homebrew = {
    enable = true;
    enableFishIntegration = true;
    onActivation.autoUpdate = true;
    # Not "zap": that also trashes app data that a cask can share with another (e.g. t3-code and its nightly).
    onActivation.cleanup = "uninstall";
  };
}
