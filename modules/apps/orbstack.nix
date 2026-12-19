# Scope: OrbStack (Homebrew cask; updates itself), with its shell init and SSH config (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "orbstack" ];

  home-manager.users.${config.owner.username} = {
    programs.fish.interactiveShellInit = ''
      source ~/.orbstack/shell/init2.fish 2>/dev/null; or true
    '';
    programs.ssh.includes = [ "~/.orbstack/ssh/config" ];
  };
}
