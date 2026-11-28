# Scope: Ghostty app and its config (macOS; nixpkgs ghostty is Linux-only) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.ghostty-bin ];

  home-manager.sharedModules = [
    (
      { lib, ... }:
      {
        programs.ghostty = {
          enable = true;
          # Config only; the app is installed system-wide above.
          package = lib.mkDefault null;
          systemd.enable = lib.mkDefault false;
          settings = {
            font-family = "GeistMono NFM";
            font-size = 18;
          };
        };
      }
    )
  ];
}
