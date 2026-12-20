{ config, ... }:

{
  services.lidarr = {
    enable = true;
    group = "media";
  };

  systemd.services.lidarr = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.UMask = "0002";
  };

  homeProxy.routes.lidarr = 8686;
}
