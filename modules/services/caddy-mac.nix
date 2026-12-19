# Scope: Caddy as a launchd daemon: HTTPS on <name>.<homeProxy.domain> for private services, Tailscale clients only, wildcard cert via Cloudflare DNS; needs cloudflare_api_token (macOS) | Used by: uranus
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homeProxy;
  user = config.owner.username;
  home = config.users.users.${user}.home;
  log = "${home}/Library/Logs/caddy.log";
  caddy = pkgs.caddy.withPlugins {
    plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
    hash = "sha256-rpvV/CHi6aqTqJbMtoSDuOUIENkhOdXwbOiXtOkJEmw=";
  };
  pathRoute = path: port: ''
    handle ${path}/* {
      reverse_proxy 127.0.0.1:${toString port}
    }
  '';
  route =
    name: port:
    let
      paths = cfg.pathRoutes.${name} or { };
    in
    ''
      @${name} host ${name}.${cfg.domain}
      handle @${name} {
        ${lib.concatStrings (lib.mapAttrsToList pathRoute paths)}
        handle {
          reverse_proxy 127.0.0.1:${toString port}
        }
      }
    '';
  caddyfile = pkgs.writeText "Caddyfile" ''
    *.${cfg.domain} {
      tls {
        dns cloudflare {env.CF_API_TOKEN}
        resolvers 1.1.1.1
      }

      @outsideTailnet not remote_ip 100.64.0.0/10 fd7a:115c:a1e0::/48
      handle @outsideTailnet {
        abort
      }

      ${lib.concatStrings (lib.mapAttrsToList route cfg.routes)}
      handle {
        abort
      }
    }
  '';
  start = pkgs.writeShellScript "caddy-start" ''
    set -eu
    CF_API_TOKEN=$(cat ${config.sops.secrets.cloudflare_api_token.path})
    export CF_API_TOKEN
    exec ${lib.getExe caddy} run --adapter caddyfile --config ${caddyfile}
  '';
in
{
  options.homeProxy = {
    domain = lib.mkOption {
      type = lib.types.str;
      example = "home.example.com";
      description = "Services are served as <name>.<domain>; a wildcard DNS record points it at the Tailscale IP.";
    };
    routes = lib.mkOption {
      type = lib.types.attrsOf lib.types.port;
      default = { };
      description = "Service name to local port. Service modules add their own.";
    };
    pathRoutes = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.port);
      default = { };
      description = "Path prefixes on an existing route's host that go to another local port, as <route>.<prefix> = <port>.";
    };
  };

  config = {
    sops.secrets.cloudflare_api_token.owner = user;

    launchd.daemons.caddy.serviceConfig = {
      ProgramArguments = [ "${start}" ];
      UserName = user;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 10;
      StandardOutPath = log;
      StandardErrorPath = log;
      EnvironmentVariables = {
        HOME = home;
        SECRETS_HASH = builtins.hashFile "sha256" config.sops.secrets.cloudflare_api_token.sopsFile;
      };
    };
  };
}
