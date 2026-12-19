# Scope: Bazarr at bazarr.<domain>: subtitles for Sonarr and Radarr (NixOS) | Used by: none yet
{ config, ... }:

{
  services.bazarr = {
    enable = true;
    group = "media";
  };

  systemd.services.bazarr = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.UMask = "0002";
  };

  homeProxy.routes.bazarr = config.services.bazarr.settings.general.port;
}
