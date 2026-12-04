# Scope: OpenMausBot server container at mausbot.<domain>: chat app for a team of AI bots, with Claude Code, Codex and Grok Build from nixpkgs; devices pair with `openmausbot pair` (NixOS) | Used by: saturn
{ config, pkgs, ... }:

let
  state = "/var/lib/openmausbot";
  port = 8799;
  # The image's `maus` user.
  uid = "1001";
  engines = pkgs.buildEnv {
    name = "openmausbot-engines";
    paths = [
      pkgs.claude-code
      pkgs.codex
      pkgs.grok-build
    ];
  };
  cli = pkgs.writeShellScriptBin "openmausbot" ''
    tty=; [ -t 0 ] && tty=-t
    exec /run/wrappers/bin/sudo ${config.virtualisation.podman.package}/bin/podman exec -i $tty openmausbot openmausbot "$@"
  '';
in
{
  virtualisation.podman.enable = true;

  allowedUnfreePackages = [
    "claude-code"
    "grok-build"
  ];

  # Bridge network, not the host's: bots can't reach saturn's other loopback services. OMB_LAN lets Caddy in through the published port; requests from Caddy still need a paired session.
  virtualisation.oci-containers.containers.openmausbot = {
    image = "ghcr.io/milind-soni/openmausbot:v0.1.190@sha256:01898aaa488d4a1e6581b651f2770115caa52fa961fa8d9c5e41b451fb7a8f74";
    ports = [ "127.0.0.1:${toString port}:${toString port}" ];
    environment = {
      TZ = config.time.timeZone;
      OMB_LAN = "1";
      OMB_PUBLIC_URL = "https://mausbot.${config.homeProxy.domain}";
      OMB_SERVER_NAME = config.networking.hostName;
      OMB_CLI_PREFIX = "openmausbot";
      PATH = "${engines}/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin";
    };
    volumes = [
      "${state}:/data"
      "/nix/store:/nix/store:ro"
    ];
    extraOptions = [ "--shm-size=512m" ];
  };

  systemd.tmpfiles.rules = [ "d ${state} 0700 ${uid} ${uid} -" ];

  environment.systemPackages = [ cli ];

  homeProxy.routes.mausbot = port;
}
