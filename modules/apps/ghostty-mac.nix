# Scope: Ghostty app (Homebrew cask; updates itself) and its config (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "ghostty" ];

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      programs.ghostty = {
        enable = true;
        # Config only; the cask installs the app.
        package = lib.mkDefault null;
        systemd.enable = lib.mkDefault false;
        settings = {
          font-family = "GeistMono NFM";
          font-size = 18;
        };
      };
    };
}
