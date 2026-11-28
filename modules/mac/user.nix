# Scope: macOS user setup: PATH, sops and age, login message | Used by: mercury
{
  home-manager.sharedModules = [
    (
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          sops
          age
        ];

        home.sessionVariables.PNPM_HOME = "$HOME/Library/pnpm";

        programs.fish = {
          interactiveShellInit = ''
            if test -d /opt/homebrew/opt/mysql-client/bin
              fish_add_path /opt/homebrew/opt/mysql-client/bin
            end
          '';
        };

        home.file.".hushlogin".text = "";
      }
    )
  ];
}
