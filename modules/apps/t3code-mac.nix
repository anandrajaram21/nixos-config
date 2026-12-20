{ config, ... }:

{
  homebrew.casks = [ "t3-code@nightly" ];

  home-manager.users.${config.owner.username}.imports = [ ./t3code-settings.nix ];
}
