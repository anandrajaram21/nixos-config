# Scope: OpenBot container: self-hosted server for the OpenBot agent workspace, used from its apps through openbot.run; no web UI or open port (NixOS) | Used by: saturn
{ pkgs, ... }:

let
  version = "0.86.1";
  seccomp = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/nightly-labs/openbot/v${version}/docker/seccomp.json";
    hash = "sha256-ZlKJ5qHEEEX1UWbQsBmTySn3HfeOOjsmTzJSu44LPZ4=";
  };
in
{
  virtualisation.podman.enable = true;

  # Agents run any command inside; the container is the only boundary, so mount nothing else from the host.
  virtualisation.oci-containers.containers.openbot = {
    image = "ghcr.io/nightly-labs/openbot:${version}";
    volumes = [ "openbot-data:/data" ];
    extraOptions = [
      "--security-opt=seccomp=${seccomp}"
      "--security-opt=no-new-privileges"
      "--shm-size=1g"
      "--stop-timeout=60"
    ];
  };
}
