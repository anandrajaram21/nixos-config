# Scope: OpenCode CLI and its settings (every platform) | Used by: mercury, saturn
{
  home-manager.sharedModules = [
    ({
      programs.fish.shellAliases.oc = "opencode";

      programs.opencode = {
        enable = true;
        mutableSettings = true;
        settings.permissions = [
          {
            action = "*";
            resource = "*";
            effect = "allow";
          }
        ];
      };
    })
  ];
}
