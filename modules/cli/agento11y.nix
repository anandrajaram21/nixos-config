# Scope: agento11y (Grafana's coding-agent observability) in local mode: records Claude Code sessions on this machine and serves the app at 127.0.0.1:8765; needs claude-code.nix (every platform) | Used by: mercury, saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  version = "0.58.0";
  assets = {
    aarch64-darwin = {
      name = "darwin_arm64";
      hash = "sha256-0BBxh8ixoKIl209mZFcvfKSqvz7H6n3HgLHyG/Zpfls=";
    };
    x86_64-darwin = {
      name = "darwin_amd64";
      hash = "sha256-F24yIR9UcsQacaMf3Uh1mHQGtTYVRm7ssyijw50ZrZ0=";
    };
    x86_64-linux = {
      name = "linux_amd64";
      hash = "sha256-fwVoK18QGRbcx2Z8JlNxJs4z+Q3AkSiNVxZaCuX3ujQ=";
    };
    aarch64-linux = {
      name = "linux_arm64";
      hash = "sha256-OSWZltA4A1kM5xT/iWJo8T3yD8epv63tP8bUXE4c7F4=";
    };
  };
  asset = assets.${pkgs.stdenv.hostPlatform.system};

  agento11y = pkgs.stdenvNoCC.mkDerivation {
    pname = "agento11y";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/grafana/agento11y/releases/download/plugins%2Fagento11y%2Fv${version}/agento11y_${version}_${asset.name}.tar.gz";
      inherit (asset) hash;
    };
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      install -Dm755 agento11y $out/bin/agento11y
    '';
    meta = {
      description = "Grafana coding-agent observability CLI";
      homepage = "https://github.com/grafana/agento11y";
      license = lib.licenses.asl20;
      mainProgram = "agento11y";
      platforms = builtins.attrNames assets;
    };
  };

  # Keys this module owns in config.env; `agento11y login` may add others, which are kept.
  managedEnv = {
    AGENTO11Y_LOCAL = "true";
    AGENTO11Y_LOCAL_FORWARD = "false";
    AGENTO11Y_ANONYMOUS_USAGE_STATS = "disabled";
  };
in
{
  environment.systemPackages = [ agento11y ];

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      programs.claude-code.settings = {
        extraKnownMarketplaces.agento11y.source = {
          source = "github";
          repo = "grafana/agento11y";
        };
        enabledPlugins."agento11y-claude-code@agento11y" = true;
      };

      home.activation.agento11yConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        file="''${XDG_CONFIG_HOME:-$HOME/.config}/agento11y/config.env"
        run mkdir -p "$(dirname "$file")"
        [ -f "$file" ] || run touch "$file"
        tmp="$(mktemp)"
        grep -v -E '^(${lib.concatStringsSep "|" (lib.attrNames managedEnv)})=' "$file" > "$tmp" || true
        cat >> "$tmp" <<'EOF'
        ${lib.concatStrings (lib.mapAttrsToList (k: v: "${k}=${v}\n") managedEnv)}EOF
        run install -m 600 "$tmp" "$file"
        rm -f "$tmp"
      '';
    };
}
