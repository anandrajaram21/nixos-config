# Scope: Seerr at seerr.<domain>: movie and TV requests (NixOS) | Used by: saturn
{ config, ... }:

{
  services.seerr.enable = true;

  homeProxy.routes.seerr = config.services.seerr.port;
}
