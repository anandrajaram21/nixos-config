# Scope: cmux app and its config (macOS) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.cmux ];

  home-manager.sharedModules = [
    ({
      xdg.configFile."cmux/cmux.json".text = builtins.toJSON {
        "$schema" = "https://raw.githubusercontent.com/manaflow-ai/cmux/main/web/data/cmux.schema.json";
        schemaVersion = 1;
        app = {
          appearance = "system";
          confirmQuit = "never";
          workspaceInheritWorkingDirectory = false;
        };
        browser = {
          openTerminalLinksInCmuxBrowser = false;
          interceptTerminalOpenCommandInCmuxBrowser = false;
        };
        sidebarAppearance = {
          matchTerminalBackground = true;
          tintColor = "#000000";
          tintOpacity = 0.18;
        };
        computerUse.enabled = false;
      };
    })
  ];
}
