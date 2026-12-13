# Scope: git, gh, SSH commit signing and GitHub SSH via the sops key (every platform) | Used by: mercury, saturn, uranus
{ config, pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    git
    gh
  ];

  home-manager.users.${config.owner.username} =
    { config, osConfig, ... }:

    let
      githubKey = osConfig.sops.secrets.github_ssh_key.path;
      allowedSigners = ".ssh/allowed_signers";
    in
    {
      programs.git = {
        enable = true;
        settings.user = {
          name = osConfig.owner.fullName;
          email = osConfig.owner.email;
        };
        signing = {
          format = "ssh";
          key = githubKey;
          signByDefault = true;
        };
        settings.gpg.ssh.allowedSignersFile = "${config.home.homeDirectory}/${allowedSigners}";
      };

      programs.gh.enable = true;

      home.file.${allowedSigners}.text = ''
        ${config.programs.git.settings.user.email} ${osConfig.owner.sshSigningKey}
      '';

      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings."github.com" = {
          User = "git";
          IdentityFile = githubKey;
          IdentitiesOnly = true;
        };
      };
    };
}
