# Scope: Host entry point (nix-darwin) | Host: uranus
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
    ../../modules/cli/opencode.nix
    ../../modules/cli/antigravity-cli.nix
    ../../modules/mac/defaults.nix
    ../../modules/mac/user.nix
    ../../modules/mac/wallpaper.nix
    ../../modules/mac/remote-access.nix
    ../../modules/apps/1password-mac.nix
    ../../modules/apps/ghostty-mac.nix
    ../../modules/apps/helium-browser-mac.nix
    ../../modules/apps/openbot-mac.nix
    ../../modules/apps/orbstack.nix
    ../../modules/apps/rex.nix
    ../../modules/apps/t3code-mac.nix
    ../../modules/apps/tailscale-app.nix
    ../../modules/apps/tinycast.nix
    ../../modules/apps/vorssaint.nix
    ../../modules/apps/vscode-mac.nix
    ../../modules/apps/xcode.nix
    ../../modules/apps/zen-browser-mac.nix
    ../../modules/services/caddy-mac.nix
    ../../modules/services/cliproxyapi-mac.nix
    ../../modules/services/oh-my-cpa-mac.nix
  ];

  networking.hostName = "uranus";
  networking.computerName = "uranus";

  homeProxy.domain = config.owner.homeDomain;
  cliproxy.url = "https://cliproxy.${config.homeProxy.domain}";
  cliproxyapi.settings.management.panel-github-repository = "https://github.com/anandrajaram21/Cli-Proxy-API-Management-Center";

  nixpkgs.hostPlatform = "aarch64-darwin";

  users.users.${config.owner.username}.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINrmz9lXsHdKIIsF7C8pPhASp26icrNWPudfVBOk2GTC saturn"
  ];

  # Install release; never change.
  system.stateVersion = 7;

  home-manager.users.${config.owner.username} = {
    # Install release; never change.
    home.stateVersion = "26.11";
  };
}
