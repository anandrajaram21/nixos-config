# Scope: InputLock, Homebrew cask from its own tap: keeps the sound input on the chosen mic (macOS) | Used by: mercury
{
  homebrew.taps = [
    {
      name = "anandrajaram21/inputlock";
      clone_target = "https://github.com/anandrajaram21/InputLock";
    }
  ];
  homebrew.casks = [ "anandrajaram21/inputlock/inputlock" ];
}
