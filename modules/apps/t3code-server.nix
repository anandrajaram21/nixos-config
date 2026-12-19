# Scope: T3 Code server, installed and updated by T3's own installer as a user service; lets it run at boot, sets what `t3 service protect` would (it can't write /etc on NixOS), and its settings (NixOS) | Used by: none yet
{ config, lib, ... }:

let
  user = config.owner.username;
  uid = toString config.users.users.${user}.uid;
  dropin = {
    overrideStrategy = "asDropin";
  };
  protect = file: text: { "systemd/${file}.d/90-t3code-protect.conf".text = text; };
in
{
  users.users.${user}.linger = true;

  systemd.slices = {
    user = dropin // {
      sliceConfig.MemoryLow = "2G";
    };
    "user-${uid}" = dropin // {
      sliceConfig.MemoryLow = "2G";
    };
    system = dropin // {
      sliceConfig.MemoryLow = "512M";
    };
  };

  systemd.services = {
    "user@${uid}" = dropin // {
      serviceConfig = {
        MemoryLow = "2G";
        OOMScoreAdjust = -900;
      };
    };
    tailscaled = lib.mkIf config.services.tailscale.enable {
      serviceConfig = {
        MemoryLow = "256M";
        OOMScoreAdjust = -900;
      };
    };
    sshd = lib.mkIf config.services.openssh.enable {
      serviceConfig = {
        MemoryLow = "256M";
        OOMScoreAdjust = -900;
      };
    };
  };

  home-manager.users.${user} = {
    imports = [ ./t3code-settings.nix ];

    xdg.configFile =
      protect "user.conf" "[Manager]\nDefaultOOMScoreAdjust=200\n"
      // protect "user/app.slice" "[Slice]\nMemoryLow=1536M\n"
      // protect "user/init.scope" "[Scope]\nMemoryLow=256M\n"
      // protect "user/t3code.service" "[Service]\nOOMScoreAdjust=-900\n";
  };
}
