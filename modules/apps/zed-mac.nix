# Scope: Zed editor (Homebrew cask; updates itself), with its settings merged into ~/.config/zed/settings.json on every switch (macOS) | Used by: mercury
{ config, ... }:

let
  eslintOnSave = {
    code_actions_on_format."source.fixAll.eslint" = true;
    format_on_save = "on";
  };
in
{
  homebrew.casks = [ "zed" ];

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      programs.zed-editor = {
        enable = true;
        package = lib.mkDefault null;
        extensions = [
          "php"
          "phpcs"
          "nix"
          "modus-themes"
        ];
        userSettings = {
          vim_mode = true;
          relative_line_numbers = "enabled";
          base_keymap = "VSCode";

          buffer_font_family = "GeistMono NFM";
          ui_font_size = 18;
          buffer_font_size = 18;
          theme = {
            mode = "system";
            light = "Modus Operandi Deuteranopia";
            dark = "Modus Vivendi Deuteranopia";
          };

          languages = {
            PHP = {
              language_servers = [
                "phpantom"
                "phpcs"
              ];
              formatter = [ ];
              code_actions_on_format."source.fixAll.phpcs" = true;
              format_on_save = "on";
            };
            TypeScript = eslintOnSave;
            TSX = eslintOnSave;
            JavaScript = eslintOnSave;
            Nix.language_servers = [ "nixd" ];
          };
        };
      };
    };
}
