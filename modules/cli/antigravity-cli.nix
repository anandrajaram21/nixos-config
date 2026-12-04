# Scope: Antigravity CLI; routes through cliproxy's OpenAI API when cliproxy.url is set (every platform) | Used by: mercury, saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cliproxyUrl = config.cliproxy.url;
  keyFile = config.sops.secrets.cliproxyapi_api_key.path;

  # nixpkgs still ships 1.5.21; T3 Code needs `agy usage` (1.5.22+) to show
  # limits. Sources come from
  # https://storage.googleapis.com/antigravity-public/antigravity-cli/<version>/manifest.json
  # The overlay turns itself off once nixpkgs reaches this version.
  version = "1.5.24";
  base = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.24-5270640559783936";
  sources = {
    inherit version;
    platforms = {
      aarch64-darwin.libSystem = {
        url = "${base}/darwin-arm/cli_mac_arm64.tar.gz";
        hash = "sha512-XLF/1ZMuaG1xW4frSluQHY0jozUKrXMhD04eyO/c6QWKDSQBCEWY7s/qa9B0sO+sLFrodKVuo1UtSvlgkRl+KA==";
      };
      aarch64-linux = {
        glibc = {
          url = "${base}/linux-arm/cli_linux_arm64.tar.gz";
          hash = "sha512-U0nM7D17r8NsvdBiN6GQcXwk31cojLzCZjb+xLnS82b/czfMHGTFDgKK0lHeKkjhuDuqoGgvunkh5eMUmTYYbA==";
        };
        musl = {
          url = "${base}/linux-arm-musl/cli_linux_arm64_musl.tar.gz";
          hash = "sha512-xnuhtHyInXZhFulURujQY+pXVw0tw8EMFXEWuj4wb++5Oa4Jxo7+Yvk/1VzVD2GyMwZgfOqnMm5D0uYXF2eRJA==";
        };
      };
      x86_64-linux = {
        glibc = {
          url = "${base}/linux-x64/cli_linux_x64.tar.gz";
          hash = "sha512-ADZiiVedHjDmWouY//9Z7ek488L68LIWcB4sePDptxQGAmqT/O2GrsmHRuUvTFCc9/WiqWgx0EQd4fNNoeIP5A==";
        };
        musl = {
          url = "${base}/linux-x64-musl/cli_linux_x64_musl.tar.gz";
          hash = "sha512-2egr4rOW6ThXHwKkS8JGtroKx4oe2C7pL/nfEDqbCVL4W/Onshz6mFltfKeYEMZQjpLD/1JkZOJdLfkhdZZezQ==";
        };
      };
    };
  };

  # The first model is agy's default; the list replaces the gateway's own catalog.
  # agy reads a trailing -high/-xhigh as an effort level and strips it before
  # sending, so cliproxy's Antigravity models, whose ids end that way, need a
  # "(level)" suffix to reach cliproxy intact. cliproxy reads that suffix as the
  # thinking level.
  agyModels = [
    "gemini-4-neon-xhigh(medium)"
    "gemini-4-neon-xhigh(high)"
    "gemini-4-neon-xhigh(xhigh)"
    "gemini-4-neon-xhigh(low)"
    "gemini-4-hydrogen-xhigh(xhigh)"
    "gemini-4-carbon-high(high)"
    "gemini-3.8-flash-tiered"
    "claude-opus-5-5"
    "claude-sonnet-5-5"
    "claude-opus-5-5-high(high)"
    "claude-sonnet-5-5-high(high)"
  ];

  agy =
    if cliproxyUrl == null then
      pkgs.antigravity-cli
    else
      pkgs.symlinkJoin {
        name = "antigravity-cli-cliproxy-${pkgs.antigravity-cli.version}";
        paths = [ pkgs.antigravity-cli ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/agy \
            --set-default AGY_LLM_GATEWAY_URL ${lib.escapeShellArg cliproxyUrl} \
            --set-default AGY_LLM_GATEWAY_WIRE_PROTOCOL openai \
            --set-default AGY_LLM_GATEWAY_MODELS ${lib.escapeShellArg (lib.concatStringsSep "," agyModels)} \
            --run ${lib.escapeShellArg ''
              if [ -z "''${AGY_LLM_GATEWAY_API_KEY-}" ] && [ -r ${lib.escapeShellArg keyFile} ]; then
                AGY_LLM_GATEWAY_API_KEY="$(${lib.getExe' pkgs.coreutils "tr"} -d '\r\n' < ${lib.escapeShellArg keyFile})"
                export AGY_LLM_GATEWAY_API_KEY
              fi''}
        '';
      };
in
{
  nixpkgs.overlays = [
    (final: prev: {
      antigravity-cli =
        if lib.versionOlder prev.antigravity-cli.version version then
          prev.antigravity-cli.overrideAttrs (old: {
            passthru = old.passthru // {
              inherit sources;
            };
          })
        else
          prev.antigravity-cli;
    })
  ];

  environment.systemPackages = [ agy ];
  allowedUnfreePackages = [ "antigravity-cli" ];
}
