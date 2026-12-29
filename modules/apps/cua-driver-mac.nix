{ config, ... }:

{
  homebrew.casks = [ "cuadriver" ];

  home-manager.users.${config.owner.username}.programs.t3code.userSettings.mcpServers.cua-driver = {
    enabled = true;
    transport = {
      type = "stdio";
      command = "/opt/homebrew/bin/cua-driver";
      args = [ "mcp" ];
      env = [ ];
    };
  };
}
