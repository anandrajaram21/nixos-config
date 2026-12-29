{ config, ... }:

{
  imports = [
    ../../modules/base/shared.nix
    ../../modules/base/fonts.nix
    ../../modules/base/darwin.nix
    ../../modules/cli/shell.nix
    ../../modules/cli/git.nix
    ../../modules/cli/ssh.nix
    ../../modules/cli/dev.nix
    ../../modules/cli/claude-code.nix
    ../../modules/cli/claude-code-work.nix
    ../../modules/cli/opencode.nix
    ../../modules/cli/antigravity-cli.nix
    ../../modules/cli/wpf.nix
    ../../modules/mac/defaults.nix
    ../../modules/mac/user.nix
    ../../modules/mac/wallpaper.nix
    ../../modules/apps/1password-mac.nix
    ../../modules/apps/betterdisplay.nix
    ../../modules/apps/cua-driver-mac.nix
    ../../modules/apps/ghostty-mac.nix
    ../../modules/apps/grok-bot.nix
    ../../modules/apps/helium-browser-mac.nix
    ../../modules/apps/hex.nix
    ../../modules/apps/inputlock.nix
    ../../modules/apps/local-mac.nix
    ../../modules/apps/obsidian-mac.nix
    ../../modules/apps/openbot-mac.nix
    ../../modules/apps/orbstack.nix
    ../../modules/apps/rex.nix
    ../../modules/apps/slack-mac.nix
    ../../modules/apps/spaceman.nix
    ../../modules/apps/spotify-mac.nix
    ../../modules/apps/t3code-mac.nix
    ../../modules/apps/tablepro.nix
    ../../modules/apps/tailscale-app.nix
    ../../modules/apps/tinycast.nix
    ../../modules/apps/velja.nix
    ../../modules/apps/vorssaint.nix
    ../../modules/apps/vscode-mac.nix
    ../../modules/apps/zed-mac.nix
    ../../modules/apps/zoom-mac.nix
  ];

  networking.hostName = "mercury";
  networking.computerName = "mercury";

  cliproxy.url = "https://cliproxy.${config.owner.homeDomain}";

  nixpkgs.hostPlatform = "aarch64-darwin";

  system.defaults.screensaver.askForPasswordDelay = 14400;

  system.stateVersion = 7;

  home-manager.users.${config.owner.username} =
    { config, lib, ... }:
    {
      programs.t3code.userSettings.mcpServers = {
        browse = {
          enabled = true;
          transport = {
            type = "stdio";
            command = "${config.home.homeDirectory}/.local/bin/browse";
            args = [ "mcp" ];
            env = [ ];
          };
        };
        cloudflare = {
          enabled = true;
          transport = {
            type = "http";
            url = "https://mcp.cloudflare.com/mcp";
            headers = [ ];
          };
        };
      };

      home.activation.lifeDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p "$HOME/Life/Work" "$HOME/Life/Personal"
      '';

      home.stateVersion = "26.11";
    };
}
