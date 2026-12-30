{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.claude-code ];
  allowedUnfreePackages = [ "claude-code" ];

  # Newer than the locked nixpkgs; ignored once nixpkgs catches up. Checksums: downloads.claude.ai/claude-code-releases/<version>/manifest.zst.json
  nixpkgs.overlays = [
    (_: prev: {
      claude-code =
        if prev.lib.versionOlder prev.claude-code.version "2.1.358" then
          prev.claude-code.override {
            manifest = {
              version = "2.1.358";
              platforms = {
                darwin-arm64 = {
                  binary = "claude.zst";
                  checksum = "10d701d71c8f1905ae74e59ce61f726a2a2e728f4759c0d3d8e700e15ea6d817";
                };
                linux-x64 = {
                  binary = "claude.zst";
                  checksum = "b6c7bb2d1f4e027908d26d995486368c4e28b394a9f2534d3dadfbc1660b3612";
                };
              };
            };
          }
        else
          prev.claude-code;
    })
  ];

  home-manager.users.${config.owner.username} =
    {
      lib,
      osConfig,
      pkgs,
      ...
    }:

    let
      cliproxyUrl = osConfig.cliproxy.url;
      keyFile = osConfig.sops.secrets.cliproxyapi_api_key.path;

      authHelper = pkgs.writeShellScript "claude-cliproxy-auth" ''
        exec ${lib.getExe' pkgs.coreutils "tr"} -d '\r\n' < ${lib.escapeShellArg keyFile}
      '';
    in
    {
      programs.claude-code = {
        enable = true;
        mutableSettings = true;
        settings = {
          model = "claude-opus-5-6";
          effortLevel = "medium";
          permissions.defaultMode = "bypassPermissions";
          skipDangerousModePermissionPrompt = true;
          autoMemoryEnabled = false;
          attribution = {
            commit = "";
            pr = "";
          };
          env = {
            # Restore upstream default; nixpkgs' wrapper forces "system", which on macOS drops bundled roots once a custom CA is in System.keychain.
            CLAUDE_CODE_CERT_STORE = "bundled,system";
          }
          // lib.optionalAttrs (cliproxyUrl != null) {
            ANTHROPIC_BASE_URL = cliproxyUrl;
          };
        }
        // lib.optionalAttrs (cliproxyUrl != null) {
          apiKeyHelper = toString authHelper;
        };
      };
    };
}
