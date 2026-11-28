# Scope: OrbStack, with its shell init and SSH config (macOS) | Used by: mercury
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.orbstack ];
  allowedUnfreePackages = [ "orbstack" ];

  home-manager.sharedModules = [
    ({
      programs.fish.interactiveShellInit = ''
        source ~/.orbstack/shell/init2.fish 2>/dev/null; or true
      '';
      programs.ssh.includes = [ "~/.orbstack/ssh/config" ];
    })
  ];
}
