{
  config,
  inputs,
  pkgs,
  ...
}:

{
  environment.systemPackages = [ inputs.wp-fast.packages.${pkgs.stdenv.hostPlatform.system}.default ];

  home-manager.users.${config.owner.username}.programs.t3code.userSettings.mcpServers.wpf = {
    enabled = true;
    transport = {
      type = "stdio";
      command = "/run/current-system/sw/bin/wpf";
      args = [ "mcp" ];
      env = [ ];
    };
  };
}
