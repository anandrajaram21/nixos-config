{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.opencode ];

  # Newer than the locked nixpkgs; ignored once nixpkgs catches up. Prebuilt, since building from source needs new dependency hashes each time.
  nixpkgs.overlays = [
    (
      final: prev:
      let
        version = "2.7.0";
      in
      {
        opencode =
          if
            prev.stdenv.hostPlatform.system == "aarch64-darwin"
            && prev.lib.versionOlder prev.opencode.version version
          then
            final.stdenvNoCC.mkDerivation {
              pname = "opencode";
              inherit version;
              src = final.fetchurl {
                url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
                hash = "sha256-JBuEajAIxrXKCR9Q2c7c/OvSGymNUem4PEUbsoIaBVw=";
              };
              # OpenCode creates $TMPDIR/opencode, so the binary can't be unpacked there.
              unpackPhase = "unzip -q $src -d source";
              sourceRoot = "source";
              nativeBuildInputs = [
                final.installShellFiles
                final.makeBinaryWrapper
                final.unzip
                final.writableTmpDirAsHomeHook
              ];
              # Stripping would break the bundled binary and its signature.
              dontStrip = true;
              installPhase = ''
                runHook preInstall
                install -Dm755 opencode $out/bin/opencode
                wrapProgram $out/bin/opencode \
                  --set OPENCODE_DISABLE_AUTOUPDATE true \
                  --prefix PATH : ${final.lib.makeBinPath [ final.sysctl ]} \
                  --suffix PATH : ${final.lib.makeBinPath [ final.ripgrep ]}
                installShellCompletion --cmd opencode \
                  --bash <($out/bin/opencode --completions bash) \
                  --zsh <($out/bin/opencode --completions zsh) \
                  --fish <($out/bin/opencode --completions fish)
                runHook postInstall
              '';
              inherit (prev.opencode) meta;
            }
          else
            prev.opencode;
      }
    )
  ];

  home-manager.users.${config.owner.username} = {
    programs.fish.shellAliases.oc = "opencode";

    programs.opencode = {
      enable = true;
      mutableSettings = true;
      settings.permissions = [
        {
          action = "*";
          resource = "*";
          effect = "allow";
        }
      ];
    };
  };
}
