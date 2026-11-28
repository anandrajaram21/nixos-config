# Scope: Prowlarr at prowlarr.<domain>: indexers for Sonarr, Radarr and Lidarr (NixOS) | Used by: saturn
{
  services.prowlarr.enable = true;

  homeProxy.routes.prowlarr = 9696;
}
