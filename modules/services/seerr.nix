{ config, ... }:

{
  services.seerr.enable = true;

  homeProxy.routes.seerr = config.services.seerr.port;
}
