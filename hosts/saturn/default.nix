# Scope: Host entry point (NixOS) | Host: saturn
{
  config,
  lib,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/base/shared.nix
    ../../modules/base/fonts.nix
    ../../modules/base/nixos.nix
    ../../modules/base/server.nix
    ../../modules/hardware/nvidia.nix
    ../../modules/cli/shell.nix
    ../../modules/cli/git.nix
    ../../modules/cli/dev.nix
    ../../modules/cli/claude-code.nix
    ../../modules/cli/opencode.nix
    ../../modules/cli/grok-build.nix
    ../../modules/cli/antigravity-cli.nix
    ../../modules/apps/t3code-server.nix
    ../../modules/services/caddy.nix
    ../../modules/services/media.nix
    ../../modules/services/jellyfin.nix
    ../../modules/services/qbittorrent.nix
    ../../modules/services/prowlarr.nix
    ../../modules/services/flaresolverr.nix
    ../../modules/services/sonarr.nix
    ../../modules/services/radarr.nix
    ../../modules/services/lidarr.nix
    ../../modules/services/bazarr.nix
    ../../modules/services/seerr.nix
    ../../modules/services/slskd.nix
    ../../modules/services/soularr.nix
    ../../modules/services/beszel.nix
    ../../modules/services/beszel-agent.nix
    ../../modules/services/scrutiny.nix
    ../../modules/services/homepage.nix
    ../../modules/services/cliproxyapi.nix
    ../../modules/services/oh-my-cpa.nix
    ../../modules/services/jobhunt.nix
  ];

  # nouveau deadlocks when waking the GPU from runtime suspend.
  boot.kernelParams = lib.mkIf (!lib.elem "nvidia" config.services.xserver.videoDrivers) [
    "nouveau.runpm=0"
  ];

  hardware.enableRedistributableFirmware = true;

  # GTX 1060 is Pascal: no open modules, and 580 is the last series that supports it.
  hardware.nvidia = {
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    nvidiaPersistenced = true;
    prime = {
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };

  networking.hostName = "saturn";

  # Irreplaceable data: mounted read-write only under root-only /srv/scoobydoo; /mnt/data is a read-only view, /data (media tree) the only writable one.
  boot.supportedFilesystems = [ "ntfs" ];
  systemd.tmpfiles.rules = [ "d /srv/scoobydoo 0700 root root -" ];
  fileSystems."/srv/scoobydoo/disk" = {
    device = "/dev/disk/by-uuid/6CA2C4DCA2C4AC40";
    fsType = "ntfs-3g";
    noCheck = true;
    options = [
      "rw"
      "nofail"
      "uid=${toString config.users.users.${config.owner.username}.uid}"
      "gid=${toString config.users.groups.media.gid}"
      "dmask=002"
      "fmask=113"
    ];
  };
  fileSystems."/mnt/data" = {
    device = "/srv/scoobydoo/disk";
    fsType = "none";
    options = [
      "bind"
      "ro"
      "nofail"
    ];
  };
  fileSystems.${config.media.dataDir} = {
    device = "/srv/scoobydoo/disk/data";
    fsType = "none";
    options = [
      "bind"
      "nofail"
    ];
  };

  homeProxy.domain = config.owner.homeDomain;
  cliproxy.url = "https://cliproxy.${config.homeProxy.domain}";
  services.cliproxyapi.settings.management.panel-github-repository =
    "https://github.com/anandrajaram21/Cli-Proxy-API-Management-Center";

  services.beszel.agent.environment = {
    KEY = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBXCehA8EajgXjw0XMoOobTTimvMrG7DfP7PEyi/GHiQ";
    EXTRA_FILESYSTEMS = "/mnt/data__ScoobyDoo";
  };
  services.homepage-dashboard.widgets = [
    {
      resources = {
        label = "ScoobyDoo";
        disk = "/mnt/data";
      };
    }
  ];

  sops.secrets.cloudflare_api_token.sopsFile = ../../secrets/saturn.yaml;
  sops.secrets.cliproxyapi_management_key.sopsFile = ../../secrets/saturn.yaml;
  sops.secrets.firecrawl_api_key.sopsFile = ../../secrets/jobhunt.yaml;
  sops.secrets.deepseek_api_key.sopsFile = ../../secrets/jobhunt.yaml;
  sops.secrets.jobhunt_smtp_password.sopsFile = ../../secrets/jobhunt.yaml;

  services.jobhunt.enable = true;

  # Jellyfin on the LAN too, for the TV (plain HTTP).
  networking.firewall.interfaces.enp7s0f1.allowedTCPPorts = [ 8096 ];

  users.users.${config.owner.username}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINrmz9lXsHdKIIsF7C8pPhASp26icrNWPudfVBOk2GTC saturn"
  ];

  # Install release; never change.
  system.stateVersion = "26.05";

  # Install release; never change.
  home-manager.users.${config.owner.username}.home.stateVersion = "26.05";
}
