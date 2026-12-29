{ lib, pkgs, ... }:

let
  version = "0.90.0";
  openbot = pkgs.stdenvNoCC.mkDerivation {
    pname = "openbot";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/openbot-hub/openbot/releases/download/v${version}/OpenBot-${version}-arm64.zip";
      hash = "sha256-vCaHbsZGQ3+hOIy4vKQsuTuYw0tqXIZV83/zr7jQChQ=";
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

  # OpenBot ignores agy on PATH and only reads this variable at launch.
  launchd.user.agents.openbot-env.serviceConfig = {
    ProgramArguments = [
      "/bin/launchctl"
      "setenv"
      "OPENBOT_ANTIGRAVITY_PATH"
      "/run/current-system/sw/bin/agy"
    ];
    RunAtLoad = true;
  };
}
