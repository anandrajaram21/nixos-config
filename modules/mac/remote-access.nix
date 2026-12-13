# Scope: Remote Login (SSH) and Screen Sharing turned on (macOS) | Used by: uranus
{
  services.openssh.enable = true;

  system.activationScripts.postActivation.text = ''
    launchctl enable system/com.apple.screensharing
    launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist 2>/dev/null || true
  '';
}
