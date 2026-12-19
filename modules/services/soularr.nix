# Scope: Soularr container: fills Lidarr's wanted albums from Soulseek through slskd; no web UI, config.ini written by hand (NixOS) | Used by: none yet
{ config, ... }:

let
  data = config.media.dataDir;
  state = "/var/lib/soularr";
in
{
  virtualisation.podman.enable = true;

  virtualisation.oci-containers.containers.soularr = {
    image = "docker.io/mrusse08/soularr:v1.2.3";
    user = "${
      toString config.users.users.${config.owner.username}.uid
    }:${toString config.users.groups.media.gid}";
    environment = {
      TZ = config.time.timeZone;
      SCRIPT_INTERVAL = "300";
      WEBUI_ENABLED = "false";
    };
    volumes = [
      "${state}:/data"
      "${data}/slskd/downloads:/downloads"
    ];
    extraOptions = [
      "--network=host"
      "--umask=0002"
    ];
  };

  systemd.tmpfiles.rules = [
    "d ${state} 0750 ${toString config.users.users.${config.owner.username}.uid} media -"
  ];
  systemd.services.podman-soularr.unitConfig = {
    RequiresMountsFor = [ data ];
    ConditionPathExists = "${state}/config.ini";
  };
}
