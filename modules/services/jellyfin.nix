# Scope: Jellyfin at jellyfin.<domain>, reading the library read-only (NixOS) | Used by: none yet
{ config, ... }:

{
  services.jellyfin = {
    enable = true;
    group = "media";
  };

  systemd.services.jellyfin = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.ReadOnlyPaths = [ config.media.dataDir ];
  };

  homeProxy.routes.jellyfin = 8096;
}
