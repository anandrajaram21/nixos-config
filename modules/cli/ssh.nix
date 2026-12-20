# Scope: SSH to every host with the server key from sops, no agent; GitHub keeps its own key from git.nix (every platform) | Used by: mercury, uranus
{ config, ... }:

{
  sops.secrets.server_ssh_key.owner = config.owner.username;

  home-manager.users.${config.owner.username} =
    { osConfig, ... }:
    {
      programs.ssh = {
        enable = true;
        settings."*" = {
          IdentityFile = osConfig.sops.secrets.server_ssh_key.path;
          IdentitiesOnly = true;
          IdentityAgent = "none";
        };
      };
    };
}
