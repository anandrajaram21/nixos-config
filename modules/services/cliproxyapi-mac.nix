# Scope: CLIProxyAPI as a launchd daemon at cliproxy.<domain> through caddy-mac.nix; OAuth tokens in ~/.cli-proxy-api, log in ~/Library/Logs/cliproxyapi.log; needs cliproxyapi_api_key and cliproxyapi_management_key (macOS) | Used by: uranus
{
  config,
  lib,
  pkgs,
  ...
}:

let
  user = config.owner.username;
  home = config.users.users.${user}.home;
  stateDir = "${home}/.cli-proxy-api";
  log = "${home}/Library/Logs/cliproxyapi.log";
  secrets = config.sops.secrets;
  settings = lib.recursiveUpdate {
    config-version = 8;
    server = {
      host = "127.0.0.1";
      port = 8317;
      trusted-proxies = [
        "127.0.0.1"
        "::1"
      ];
    };
    oauth.auth-dir = stateDir;
    management.allow-remote = true;
    routing = {
      strategy = "round-robin";
      session-affinity = true;
      session-affinity-ttl = "1h";
      retry = {
        request-retry = 3;
        max-retry-interval = 30;
      };
    };
  } config.cliproxyapi.settings;
  baseConfig = pkgs.writeText "cliproxyapi-config.json" (builtins.toJSON settings);
  start = pkgs.writeShellScript "cliproxyapi-start" ''
    set -eu
    umask 077
    mkdir -p ${stateDir}
    ${lib.getExe pkgs.jq} \
      --rawfile api ${secrets.cliproxyapi_api_key.path} \
      --rawfile mgmt ${secrets.cliproxyapi_management_key.path} \
      '.access["api-keys"] = [$api | rtrimstr("\n")] | .management["secret-key"] = ($mgmt | rtrimstr("\n"))' \
      ${baseConfig} > ${stateDir}/config.yaml
    exec ${lib.getExe pkgs.cliproxyapi} -config ${stateDir}/config.yaml
  '';
in
{
  options.cliproxyapi.settings = lib.mkOption {
    type = lib.types.attrs;
    default = { };
    description = "Extra CLIProxyAPI settings, merged over the module's.";
  };

  config = {
    sops.secrets.cliproxyapi_api_key.owner = user;
    sops.secrets.cliproxyapi_management_key.owner = user;

    # Lets `cliproxyapi -claude-login` and the other OAuth logins run from a shell.
    environment.systemPackages = [ pkgs.cliproxyapi ];

    launchd.daemons.cliproxyapi.serviceConfig = {
      ProgramArguments = [ "${start}" ];
      UserName = user;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 10;
      StandardOutPath = log;
      StandardErrorPath = log;
      # Restarts the daemon when the encrypted secrets change.
      EnvironmentVariables.SECRETS_HASH = builtins.hashFile "sha256" secrets.cliproxyapi_management_key.sopsFile;
    };

    homeProxy.routes.cliproxy = 8317;
  };
}
