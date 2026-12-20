{ config, ... }:
{
  services.openssh.enable = true;

  system.activationScripts.postActivation.text = ''
    launchctl enable system/com.apple.screensharing
    launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist 2>/dev/null || true
    # Remote Management overrides Screen Sharing access; without this the owner's login is rejected as a wrong password
    /System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart \
      -configure -users ${config.owner.username} -access -on -privs -all >/dev/null
  '';
}
