# Scope: Prowlarr at prowlarr.<domain>: indexers for Sonarr, Radarr and Lidarr (NixOS) | Used by: none yet
{
  services.prowlarr.enable = true;

  homeProxy.routes.prowlarr = 9696;
}
