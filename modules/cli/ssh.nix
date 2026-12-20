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
