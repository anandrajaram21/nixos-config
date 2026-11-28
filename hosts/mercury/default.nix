# Scope: Host entry point (nix-darwin) | Host: mercury
{ config, ... }:

{
  imports = [
    ../../modules/base/shared.nix
    ../../modules/base/fonts.nix
    ../../modules/base/darwin.nix
    ../../modules/mac/defaults.nix
    ../../modules/apps/1password.nix
    ../../modules/cli/antigravity-cli.nix
    ../../modules/apps/betterdisplay.nix
    ../../modules/apps/cmux.nix
    ../../modules/apps/ghostty.nix
    ../../modules/apps/grok-bot.nix
    ../../modules/system/apps/grok-build.nix
    ../../modules/apps/helium-browser.nix
    ../../modules/apps/hex.nix
    ../../modules/apps/local.nix
    ../../modules/apps/obsidian.nix
    ../../modules/apps/orbstack.nix
    ../../modules/apps/raycast.nix
    ../../modules/apps/slack.nix
    ../../modules/apps/spotify.nix
    ../../modules/apps/t3code-cask.nix
    ../../modules/apps/tablepro.nix
    ../../modules/apps/tailscale-app.nix
    ../../modules/apps/velja.nix
    ../../modules/apps/vorssaint.nix
    ../../modules/apps/vscode.nix
    ../../modules/apps/zoom.nix
  ];

  networking.hostName = "mercury";
  networking.computerName = "mercury";

  cliproxy.url = "https://cliproxy.home.anandrajaram.dev";

  nixpkgs.hostPlatform = "aarch64-darwin";

  # Install release; never change.
  system.stateVersion = 7;

  home-manager.users.${config.owner.username} =
    { lib, ... }:
    {
      imports = [
        ../../modules/cli/shell.nix
        ../../modules/cli/git.nix
        ../../modules/cli/dev.nix
        ../../modules/cli/claude-code.nix
        ../../modules/cli/opencode.nix
        ../../modules/mac/user.nix
        ../../modules/mac/wallpaper.nix
        ../../modules/home/apps/1password.nix
        ../../modules/home/apps/cmux.nix
        ../../modules/home/apps/ghostty.nix
        ../../modules/home/apps/grok-build.nix
        ../../modules/home/apps/hex.nix
        ../../modules/home/apps/orbstack.nix
        ../../modules/home/apps/t3code.nix
        ../../modules/home/apps/vorssaint.nix
      ];

      home.activation.lifeDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run mkdir -p "$HOME/Life/Work" "$HOME/Life/Personal"
      '';

      programs.ssh.settings."saturn saturn.onca-minor.ts.net".HostName = "saturn";

      # Install release; never change.
      home.stateVersion = "26.11";
    };
}
