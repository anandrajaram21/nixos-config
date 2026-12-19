# Scope: Sonarr at sonarr.<domain>: TV, imported into the media tree (NixOS) | Used by: none yet
{ config, lib, ... }:

{
  services.sonarr = {
    enable = true;
    group = "media";
  };

  systemd.services.sonarr = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.UMask = lib.mkForce "0002";
  };

  homeProxy.routes.sonarr = 8989;
}
