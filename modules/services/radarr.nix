# Scope: Radarr at radarr.<domain>: movies, imported into the media tree (NixOS) | Used by: none yet
{ config, lib, ... }:

{
  services.radarr = {
    enable = true;
    group = "media";
  };

  systemd.services.radarr = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.UMask = lib.mkForce "0002";
  };

  homeProxy.routes.radarr = 7878;
}
