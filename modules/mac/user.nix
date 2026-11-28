# Scope: User setup: pnpm home, sops and age, login message (macOS) | Used by: mercury
{ config, ... }:

{
  home-manager.users.${config.owner.username} =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        sops
        age
      ];

      home.sessionVariables.PNPM_HOME = "$HOME/Library/pnpm";

      home.file.".hushlogin".text = "";
    };
}
