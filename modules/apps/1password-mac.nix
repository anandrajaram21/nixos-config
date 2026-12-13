# Scope: 1Password (Homebrew cask), and SSH through its agent; GitHub uses the sops key from git.nix (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "1password" ];

  home-manager.users.${config.owner.username} = {
    programs.ssh.settings = {
      "github.com".IdentityAgent = "none";
      "*".IdentityAgent = ''"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"'';
    };
  };
}
