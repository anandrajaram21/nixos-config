# Scope: Caddy: HTTPS on <name>.<homeProxy.domain> for private services, Tailscale only, wildcard cert via Cloudflare DNS (NixOS) | Used by: saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homeProxy;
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
    if paths == { } then
      ''
        @${name} host ${name}.${cfg.domain}
        handle @${name} {
          reverse_proxy 127.0.0.1:${toString port}
        }
      ''
    else
      ''
        @${name} host ${name}.${cfg.domain}
        handle @${name} {
          ${lib.concatStrings (lib.mapAttrsToList pathRoute paths)}
          handle {
            reverse_proxy 127.0.0.1:${toString port}
          }
        }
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
      example = {
        cliproxy."/usage-collector" = 8318;
      };
      description = "Path prefixes on an existing route's host that go to another local port, as <route>.<prefix> = <port>.";
    };
  };

  config = {
    services.caddy = {
      enable = true;
      package = pkgs.caddy.withPlugins {
        plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
        hash = "sha256-rpvV/CHi6aqTqJbMtoSDuOUIENkhOdXwbOiXtOkJEmw=";
      };
      environmentFile = config.sops.templates."caddy.env".path;
      virtualHosts."*.${cfg.domain}".extraConfig = ''
        tls {
          dns cloudflare {env.CF_API_TOKEN}
          resolvers 1.1.1.1
        }

        ${lib.concatStrings (lib.mapAttrsToList route cfg.routes)}
        handle {
          abort
        }
      '';
    };

    # The host declares sops.secrets.cloudflare_api_token (Zone > DNS > Edit, this zone only).
    sops.templates."caddy.env" = {
      content = "CF_API_TOKEN=${config.sops.placeholder.cloudflare_api_token}\n";
      owner = "caddy";
    };

    # Restart on switch when the template or its encrypted secrets change.
    systemd.services.caddy.restartTriggers = [
      config.sops.templates."caddy.env".content
    ]
    ++ map (s: builtins.hashFile "sha256" config.sops.secrets.${s}.sopsFile) [ "cloudflare_api_token" ];

    networking.firewall.interfaces.tailscale0 = {
      allowedTCPPorts = [
        80
        443
      ];
      allowedUDPPorts = [ 443 ];
    };
  };
}
