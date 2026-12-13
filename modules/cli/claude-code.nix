# Scope: Claude Code CLI and its settings; routes through cliproxy when cliproxy.url is set (every platform) | Used by: mercury, saturn, uranus
{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.claude-code ];
  allowedUnfreePackages = [ "claude-code" ];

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
          model = "claude-opus-5-5";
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
