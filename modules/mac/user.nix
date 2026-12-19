# Scope: User setup: pnpm home, sops and age, login message, passwordless darwin-rebuild (macOS) | Used by: mercury, uranus
{ config, pkgs, ... }:

{
  # Security: lets the owner run darwin-rebuild as root without a password, which is effectively passwordless root.
  security.sudo.extraConfig = ''
    ${config.owner.username} ALL=(root) NOPASSWD: /run/current-system/sw/bin/darwin-rebuild
  '';

  environment.systemPackages = with pkgs; [
    sops
    age
  ];

  home-manager.users.${config.owner.username} = {
    home.sessionVariables.PNPM_HOME = "$HOME/Library/pnpm";

    home.file.".hushlogin".text = "";
  };
}
