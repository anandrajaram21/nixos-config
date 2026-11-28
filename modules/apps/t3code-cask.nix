# Scope: T3 Code Nightly (official Homebrew cask with T3 Connect; updates itself) and its settings (macOS) | Used by: mercury
{
  homebrew.casks = [ "t3-code@nightly" ];

  home-manager.sharedModules = [ ./t3code-settings.nix ];
}
