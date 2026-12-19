# Scope: Oh My CPA as a launchd daemon at omc.<domain>: web console for CLIProxyAPI with request records, pricing and insights; reads its usage stream, data in ~/.oh-my-cpa, needs caddy-mac.nix and cliproxyapi-mac.nix (macOS) | Used by: uranus
{
  config,
  lib,
  pkgs,
  ...
}:

let
  version = "0.4.21";
  port = 8319;
  user = config.owner.username;
  home = config.users.users.${user}.home;
  stateDir = "${home}/.oh-my-cpa";
  log = "${home}/Library/Logs/oh-my-cpa.log";
  omc = pkgs.stdenvNoCC.mkDerivation {
    pname = "oh-my-cpa";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/WizisCool/oh-my-cpa/releases/download/v${version}/oh-my-cpa_${version}_darwin_arm64.tar.gz";
      hash = "sha256-Ryj2uGH7qTR/0yLrNUIbo8k8yBhrCGnwZLZfxwIalJc=";
    };
    sourceRoot = ".";
    dontFixup = true;
    installPhase = ''
      install -Dm755 oh-my-cpa $out/bin/oh-my-cpa
    '';
    meta.platforms = [ "aarch64-darwin" ];
  };
  start = pkgs.writeShellScript "oh-my-cpa-start" ''
    set -eu
    umask 077
    mkdir -p ${stateDir}
    # The master key encrypts the database, so it is created once and kept next to it.
    if [ ! -s ${stateDir}/master-key ]; then
      ${pkgs.openssl}/bin/openssl rand -hex 32 > ${stateDir}/master-key
    fi
    OMCPA_MASTER_KEY=$(cat ${stateDir}/master-key)
    OMCPA_CPA_MANAGEMENT_KEY=$(cat ${config.sops.secrets.cliproxyapi_management_key.path})
    export OMCPA_MASTER_KEY OMCPA_CPA_MANAGEMENT_KEY
    cd ${stateDir}
    exec ${omc}/bin/oh-my-cpa
  '';
in
{
  cliproxyapi.settings.observability.usage = {
    usage-statistics-enabled = true;
    redis-usage-queue-retention-seconds = 3600;
  };

  launchd.daemons.oh-my-cpa.serviceConfig = {
    ProgramArguments = [ "${start}" ];
    UserName = user;
    RunAtLoad = true;
    KeepAlive = true;
    ThrottleInterval = 10;
    StandardOutPath = log;
    StandardErrorPath = log;
    EnvironmentVariables = {
      HOME = home;
      OMCPA_LISTEN_ADDR = "127.0.0.1:${toString port}";
      OMCPA_DATA_DIR = stateDir;
      OMCPA_CPA_BASE_URL = "http://127.0.0.1:8317";
      OMCPA_PUBLIC_URL = "https://omc.${config.homeProxy.domain}";
      OMCPA_TRUSTED_PROXY_CIDRS = "127.0.0.1/32,::1/128";
      OMCPA_USAGE_INGEST_MODE = "auto";
      OMCPA_UPDATER_ENABLED = "false";
      TZ = config.owner.timeZone;
      SECRETS_HASH = builtins.hashFile "sha256" config.sops.secrets.cliproxyapi_management_key.sopsFile;
    };
  };

  homeProxy.routes.omc = port;
}
