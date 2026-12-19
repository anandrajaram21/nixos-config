# Scope: Oh My CPA at omc.<domain>: web console for CLIProxyAPI with request records, pricing and insights; reads its usage stream and needs cliproxyapi.nix (NixOS) | Used by: none yet
{
  config,
  lib,
  pkgs,
  ...
}:

let
  version = "0.4.21";
  port = 8319;
  stateDir = "/var/lib/oh-my-cpa";
  upstream = config.services.cliproxyapi.settings.server;
  omc = pkgs.stdenvNoCC.mkDerivation {
    pname = "oh-my-cpa";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/WizisCool/oh-my-cpa/releases/download/v${version}/oh-my-cpa_${version}_linux_amd64.tar.gz";
      hash = "sha256-aPfgKV7rF+bsDojQuyu/PG1XXWkwmyKT/gZ+Lme1UM4=";
    };
    sourceRoot = ".";
    dontFixup = true;
    installPhase = ''
      install -Dm755 oh-my-cpa $out/bin/oh-my-cpa
    '';
    meta.platforms = [ "x86_64-linux" ];
  };
  start = pkgs.writeShellScript "oh-my-cpa-start" ''
    set -eu
    # The master key encrypts the database, so it is created once and kept next to it.
    if [ ! -s ${stateDir}/master-key ]; then
      (umask 077; ${pkgs.openssl}/bin/openssl rand -hex 32 > ${stateDir}/master-key)
    fi
    OMCPA_MASTER_KEY=$(cat ${stateDir}/master-key)
    OMCPA_CPA_MANAGEMENT_KEY=$(cat "$CREDENTIALS_DIRECTORY/management-key")
    export OMCPA_MASTER_KEY OMCPA_CPA_MANAGEMENT_KEY
    exec ${omc}/bin/oh-my-cpa
  '';
in
{
  services.cliproxyapi.settings.observability.usage = {
    usage-statistics-enabled = true;
    redis-usage-queue-retention-seconds = lib.mkDefault 3600;
  };

  environment.systemPackages = [ omc ];

  systemd.services.oh-my-cpa = {
    description = "Oh My CPA";
    wantedBy = [ "multi-user.target" ];
    after = [ "cliproxyapi.service" ];
    wants = [ "cliproxyapi.service" ];
    environment = {
      OMCPA_LISTEN_ADDR = "127.0.0.1:${toString port}";
      OMCPA_DATA_DIR = stateDir;
      OMCPA_CPA_BASE_URL = "http://127.0.0.1:${toString upstream.port}";
      OMCPA_PUBLIC_URL = "https://omc.${config.homeProxy.domain}";
      OMCPA_TRUSTED_PROXY_CIDRS = "127.0.0.1/32,::1/128";
      OMCPA_USAGE_INGEST_MODE = "auto";
      OMCPA_UPDATER_ENABLED = "false";
      TZ = config.owner.timeZone;
    };
    restartTriggers = [
      (builtins.hashFile "sha256" config.sops.secrets.cliproxyapi_management_key.sopsFile)
    ];
    serviceConfig = {
      ExecStart = start;
      LoadCredential = "management-key:${config.sops.secrets.cliproxyapi_management_key.path}";
      DynamicUser = true;
      StateDirectory = "oh-my-cpa";
      StateDirectoryMode = "0700";
      WorkingDirectory = stateDir;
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
        "AF_UNIX"
      ];
    };
  };

  homeProxy.routes.omc = port;
}
