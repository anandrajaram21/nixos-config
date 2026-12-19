# Scope: VS Code (Homebrew cask; updates itself), `code` on the default PATH (macOS) | Used by: mercury, uranus
{
  homebrew.casks = [ "visual-studio-code" ];

  # GUI apps (e.g. T3 Code's "Open in" menu) only search the default PATH for `code`.
  system.activationScripts.postActivation.text = ''
    mkdir -p /usr/local/bin
    ln -sfn "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" /usr/local/bin/code
  '';
}
