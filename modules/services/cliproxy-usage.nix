# Scope: CLIProxyAPI usage collector: stores every request's tokens in SQLite and serves them to the management panel's Overview at cliproxy.<domain>/usage-collector; needs cliproxyapi.nix (NixOS) | Used by: saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  port = 8318;
  prefix = "/usage-collector";
  upstream = config.services.cliproxyapi.settings.server;
in
{
  services.cliproxyapi.settings.observability.usage = {
    usage-statistics-enabled = true;
    redis-usage-queue-retention-seconds = lib.mkDefault 3600;
  };

  systemd.services.cliproxy-usage = {
    description = "CLIProxyAPI usage collector";
    wantedBy = [ "multi-user.target" ];
    after = [ "cliproxyapi.service" ];
    wants = [ "cliproxyapi.service" ];
    environment = {
      CLIPROXY_HOST = "127.0.0.1";
      CLIPROXY_PORT = toString upstream.port;
      LISTEN_PORT = toString port;
      PATH_PREFIX = prefix;
      DB_PATH = "/var/lib/cliproxy-usage/usage.sqlite3";
      RETENTION_DAYS = lib.mkDefault "400";
    };
    restartTriggers = [
      (builtins.hashFile "sha256" config.sops.secrets.cliproxyapi_management_key.sopsFile)
    ];
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./cliproxy-usage.py}";
      LoadCredential = "management-key:${config.sops.secrets.cliproxyapi_management_key.path}";
      DynamicUser = true;
      StateDirectory = "cliproxy-usage";
      Restart = "always";
      RestartSec = 5;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
      ];
    };
  };

  homeProxy.pathRoutes.cliproxy.${prefix} = port;
}
