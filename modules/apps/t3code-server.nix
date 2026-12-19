# Scope: T3 Code server, installed and updated by T3's own installer as a user service; lets it run at boot, and its settings (NixOS) | Used by: saturn
{ config, ... }:

{
  users.users.${config.owner.username}.linger = true;

  home-manager.users.${config.owner.username}.imports = [ ./t3code-settings.nix ];
}
