# Scope: Zed editor (Homebrew cask; updates itself) and its config (macOS) | Used by: mercury
{ config, ... }:

{
  homebrew.casks = [ "zed" ];

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      programs.zed-editor = {
        enable = true;
        package = lib.mkDefault null;
      };
    };
}
