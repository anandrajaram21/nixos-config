# Scope: qBittorrent at qbittorrent.<domain>; BitTorrent port 6881 open for peers (NixOS) | Used by: none yet
{ config, ... }:

{
  services.qbittorrent = {
    enable = true;
    group = "media";
    webuiPort = 8080;
    torrentingPort = 6881;
  };

  systemd.services.qbittorrent = {
    unitConfig.RequiresMountsFor = [ config.media.dataDir ];
    serviceConfig.UMask = "0002";
  };

  networking.firewall = {
    allowedTCPPorts = [ 6881 ];
    allowedUDPPorts = [ 6881 ];
  };

  homeProxy.routes.qbittorrent = 8080;
}
