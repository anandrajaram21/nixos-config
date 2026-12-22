{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.claude-code ];
  allowedUnfreePackages = [ "claude-code" ];

  # Newer than the locked nixpkgs; ignored once nixpkgs catches up. Checksums: downloads.claude.ai/claude-code-releases/<version>/manifest.zst.json
  nixpkgs.overlays = [
    (_: prev: {
      claude-code =
        if prev.lib.versionOlder prev.claude-code.version "2.1.355" then
          prev.claude-code.override {
            manifest = {
              version = "2.1.355";
              platforms = {
                darwin-arm64 = {
                  binary = "claude.zst";
                  checksum = "ab57703c66f6da53767aba34309ba69dea142dcc1a39bd4845878ec6db94b026";
                };
                linux-x64 = {
                  binary = "claude.zst";
                  checksum = "e0e4c62c5d9c9ae6b8c66104ab3dedca89d8b702fddd21a219a44e4a57a18426";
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
