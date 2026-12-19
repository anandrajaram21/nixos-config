# Scope: slskd container at slskd.<domain>: Soulseek client, configured in its web UI; port 50300 open for peers (NixOS) | Used by: none yet
{ config, ... }:

let
  data = config.media.dataDir;
  state = "/var/lib/slskd";
in
{
  virtualisation.podman.enable = true;

  # Container, not the NixOS module: the module's config is read-only, so the web UI couldn't change it.
  virtualisation.oci-containers.containers.slskd = {
    image = "docker.io/slskd/slskd:0.26.2";
    user = "${
      toString config.users.users.${config.owner.username}.uid
    }:${toString config.users.groups.media.gid}";
    environment = {
      TZ = config.time.timeZone;
      SLSKD_REMOTE_CONFIGURATION = "true";
      SLSKD_NO_HTTPS = "true";
    };
    volumes = [
      "${state}:/app"
      "${data}:${data}"
    ];
    extraOptions = [
      "--network=host"
      "--umask=0002"
    ];
  };

  systemd.tmpfiles.rules = [
    "d ${state} 0750 ${toString config.users.users.${config.owner.username}.uid} media -"
    "Z ${state} - ${toString config.users.users.${config.owner.username}.uid} media -"
  ];
  systemd.services.podman-slskd.unitConfig.RequiresMountsFor = [ data ];

  networking.firewall.allowedTCPPorts = [ 50300 ];

  homeProxy.routes.slskd = 5030;
}
