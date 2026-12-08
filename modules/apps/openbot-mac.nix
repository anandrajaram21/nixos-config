# Scope: OpenBot desktop app from the official release; runs agents on this Mac and connects to other OpenBot servers (macOS) | Used by: mercury
{ lib, pkgs, ... }:

let
  version = "0.86.1";
  openbot = pkgs.stdenvNoCC.mkDerivation {
    pname = "openbot";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/nightly-labs/openbot/releases/download/v${version}/OpenBot-${version}-arm64.zip";
      hash = "sha256-oyfWC5t2qZahqDMtWcyadbIg72rygtWEc6/Z8zjXyCM=";
    };
    nativeBuildInputs = [ pkgs.unzip ];
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    # Fixup would break the app's code signature.
    dontFixup = true;
    installPhase = ''
      mkdir -p $out/Applications
      cp -R OpenBot.app $out/Applications/
    '';
    meta = {
      homepage = "https://openbot.run";
      license = lib.licenses.unfree;
      platforms = [ "aarch64-darwin" ];
    };
  };
in
{
  environment.systemPackages = [ openbot ];
  allowedUnfreePackages = [ "openbot" ];
}
