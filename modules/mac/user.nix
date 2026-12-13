# Scope: User setup: pnpm home, sops and age, login message (macOS) | Used by: mercury, uranus
{ config, pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    sops
    age
  ];

  home-manager.users.${config.owner.username} = {
    home.sessionVariables.PNPM_HOME = "$HOME/Library/pnpm";

    home.file.".hushlogin".text = "";
  };
}
