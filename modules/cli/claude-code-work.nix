{ config, ... }:

{
  home-manager.users.${config.owner.username} =
    {
      lib,
      pkgs,
      ...
    }:

    let
      configDir = "$HOME/.claude-work";

      claudeWork = pkgs.writeShellScriptBin "claude-work" ''
        export CLAUDE_CONFIG_DIR="${configDir}"
        exec ${lib.getExe pkgs.claude-code} "$@"
      '';

      settingsFile = (pkgs.formats.json { }).generate "claude-work-settings.json" {
        "$schema" = "https://json.schemastore.org/claude-code-settings.json";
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
        };
      };
    in
    {
      home.packages = [ claudeWork ];

      home.activation.claudeCodeWorkSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [[ ! -v DRY_RUN ]]; then
          target="${configDir}/settings.json"
          mkdir -p "${configDir}"
          if [[ -s "$target" ]]; then
            ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$target" ${settingsFile} > "$target.tmp"
          else
            cp ${settingsFile} "$target.tmp"
          fi
          chmod 600 "$target.tmp"
          mv "$target.tmp" "$target"
        fi
      '';
    };
}
