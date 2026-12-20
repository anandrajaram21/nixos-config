# Scope: Ardia browser, Homebrew cask from its own tap; updates itself, with a GitHub Colorblind theme in ~/.config/ardia (macOS) | Used by: mercury, uranus
{ config, ... }:

let
  githubColorblind = {
    dark = {
      accent = "#388BFD";
      formAccent = "#1F6FEB";
      formAccentPressed = "#1158C7";
      onAccent = "#FFFFFF";
      success = "#58A6FF";
      warning = "#D29922";
      destructive = "#EC8E2C";
      searchFlash = "rgba(56,139,253,0.22)";
      selection = "rgba(56,139,253,0.4)";
      textPrimary = "#E6EDF3";
      tabSelectedText = "#E6EDF3";
      textSecondary = "#8B949E";
      goButton = "#58A6FF";
      goButtonHover = "#79C0FF";
      goButtonPressed = "#388BFD";
      onPrimary = "#0D1117";
      panel = "#161B22";
      ntpBarSolid = "#161B22";
      tooltipFill = "#161B22";
      tooltipText = "#E6EDF3";
      popoverFill = "rgba(22,27,34,0.94)";
      popoverTint = "rgba(22,27,34,0.72)";
      toastFill = "rgba(22,27,34,0.9)";
      progressTrack = "#30363D";
    };
    light = {
      accent = "#0969DA";
      formAccent = "#0969DA";
      formAccentPressed = "#0550AE";
      onAccent = "#FFFFFF";
      success = "#0969DA";
      warning = "#9A6700";
      destructive = "#BC4C00";
      searchFlash = "rgba(84,174,255,0.25)";
      selection = "rgba(84,174,255,0.4)";
      textPrimary = "#1F2328";
      tabSelectedText = "#1F2328";
      textSecondary = "#656D76";
      goButton = "#0969DA";
      goButtonHover = "#218BFF";
      goButtonPressed = "#0550AE";
      onPrimary = "#FFFFFF";
    };
  };
in
{
  homebrew.taps = [ "ardia-browser/tap" ];
  homebrew.casks = [ "ardia-browser/tap/ardia" ];

  home-manager.users.${config.owner.username}.xdg.configFile = {
    "ardia/config.json".text = builtins.toJSON { theme = "github-colorblind"; };
    "ardia/themes/github-colorblind.json".text = builtins.toJSON githubColorblind;
  };
}
