{ config, ... }:

{
  services.beszel.hub = {
    enable = true;
    port = 8090;
    environment.APP_URL = "https://beszel.${config.homeProxy.domain}";
  };

  homeProxy.routes.beszel = config.services.beszel.hub.port;
}
