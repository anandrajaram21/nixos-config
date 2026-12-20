{ config, lib, ... }:

let
  cfg = config.services.beszel.agent;
in
{
  services.beszel.agent.enable = cfg.environment ? KEY;

  virtualisation.podman.dockerSocket.enable = lib.mkDefault config.virtualisation.podman.enable;

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 45876 ];
}
