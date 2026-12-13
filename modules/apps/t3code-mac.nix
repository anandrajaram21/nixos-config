# Scope: T3 Code Nightly (official Homebrew cask with T3 Connect; updates itself) and its settings (macOS) | Used by: mercury, uranus
{ config, ... }:

{
  homebrew.casks = [ "t3-code@nightly" ];

  home-manager.users.${config.owner.username}.imports = [ ./t3code-settings.nix ];
}
