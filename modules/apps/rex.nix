# Scope: Rex terminal with persistent sessions, Homebrew cask; updates itself, with its terminal font and GitHub Colorblind themes (rex-themes.json, imported from Ghostty's) set in its preferences on every switch (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "rex-app" ];

  home-manager.users.${config.owner.username} =
    { lib, pkgs, ... }:
    {
      targets.darwin.defaults."com.superlogical.rex" = {
        "Workspace.terminalFontName" = "GeistMono Nerd Font Mono";
        "Workspace.terminalFontPointSize" = 18.0;
        "Workspace.darkThemeID" = "custom-A2ED06D4-F231-4289-98CF-533B8314C91C";
        "Workspace.lightThemeID" = "custom-A68FF720-5987-40FD-9EE2-2AE41919B517";
      };

      # Rex keeps custom themes as JSON in a data value, which defaults import can't write; themes made in the app are kept.
      home.activation.rexThemes = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [[ ! -v DRY_RUN ]]; then
          current=$(/usr/bin/defaults export com.superlogical.rex - \
            | /usr/bin/plutil -extract 'Workspace\.customThemes' raw -o - - 2>/dev/null \
            | /usr/bin/base64 -D 2>/dev/null || true)
          [[ -n "$current" ]] || current='[]'
          merged=$(printf '%s' "$current" | ${lib.getExe pkgs.jq} -c --slurpfile ours ${./rex-themes.json} \
            '($ours[0] | map(.id)) as $ids | map(select(.id as $id | $ids | index($id) | not)) + $ours[0]')
          /usr/bin/defaults write com.superlogical.rex Workspace.customThemes \
            -data "$(printf '%s' "$merged" | /usr/bin/xxd -p | tr -d '\n')"
        fi
      '';
    };
}
