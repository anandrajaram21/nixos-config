# Scope: fish, starship, zoxide, direnv, neovim as editor (every platform) | Used by: mercury, saturn, uranus
{ config, pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    fish
    eza
    starship
    zoxide
    direnv
    neovim
  ];

  home-manager.users.${config.owner.username} = {
    programs.fish = {
      enable = true;
      interactiveShellInit = ''
        set fish_greeting
      '';
      shellAliases.ls = "eza -lah";
    };
    programs.starship.enable = true;
    programs.zoxide = {
      enable = true;
      options = [ "--cmd cd" ];
    };
    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    programs.neovim = {
      enable = true;
      defaultEditor = true;
    };
    home.sessionVariables.VISUAL = "nvim";
  };
}
