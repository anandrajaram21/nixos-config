# Scope: Rex terminal with persistent sessions, Homebrew cask; updates itself, and its terminal font set in its preferences on every switch (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "rex-app" ];

  home-manager.users.${config.owner.username}.targets.darwin.defaults."com.superlogical.rex" = {
    "Workspace.terminalFontName" = "GeistMono Nerd Font Mono";
    "Workspace.terminalFontPointSize" = 18.0;
  };
}
