# Scope: Settings every host needs: owner and unfree options, sops, Nix, fish (every platform) | Used by: mercury, saturn, uranus
{
  config,
  lib,
  pkgs,
  ...
}:

{
  options = {
    allowedUnfreePackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };

    owner = {
      username = lib.mkOption {
        type = lib.types.str;
        description = "Login name of the primary user on every host.";
      };
      fullName = lib.mkOption {
        type = lib.types.str;
        description = "Name used for git commits.";
      };
      email = lib.mkOption {
        type = lib.types.str;
        description = "Email used for git commits.";
      };
      sshSigningKey = lib.mkOption {
        type = lib.types.str;
        example = "ssh-ed25519 AAAA...";
        description = "Public half of the GitHub SSH key in secrets/common.yaml, used to verify signed commits.";
      };
      timeZone = lib.mkOption {
        type = lib.types.str;
        example = "Europe/London";
      };
      homeDomain = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "home.example.com";
        description = "Domain the home server serves its services under, as https://<name>.<homeDomain>.";
      };
    };

    cliproxy.url = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "https://cliproxy.home.example.com";
      description = "CLIProxyAPI base URL for AI CLI clients on this host.";
    };
  };

  config = {
    nixpkgs.config.allowUnfreePredicate = pkg: lib.elem (lib.getName pkg) config.allowedUnfreePackages;

    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    sops.defaultSopsFile = ../../secrets/common.yaml;
    sops.secrets.github_ssh_key.owner = config.owner.username;
    sops.secrets.cliproxyapi_api_key = lib.mkIf (config.cliproxy.url != null) {
      owner = config.owner.username;
    };

    time.timeZone = lib.mkDefault config.owner.timeZone;

    programs.fish.enable = true;
    users.users.${config.owner.username}.shell = pkgs.fish;
  };
}
