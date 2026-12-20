{ config, ... }:

{
  homebrew.casks = [ "ghostty" ];

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      programs.ghostty = {
        enable = true;
        package = lib.mkDefault null;
        systemd.enable = lib.mkDefault false;
        settings = {
          font-family = "GeistMono NFM";
          font-size = 18;
        };
      };
    };
}
