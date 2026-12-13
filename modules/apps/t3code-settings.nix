# Scope: T3 Code settings, merged into its files on every switch. A Home Manager module that t3code-mac, t3code-server and t3code-linux add; hosts don't import it. Adds a cliproxy usage-limit source when cliproxy.url is set (every platform) | Used by: mercury, saturn, uranus
{
  pkgs,
  lib,
  osConfig,
  ...
}:

let
  serverSettings = {
    idleCompaction = "onReturn";
    branchNamingMode = "semantic";
    defaultThreadEnvMode = "worktree";
    linkedEnvironmentsEnabled = true;
    enableDeviceSupport = true;
    enableAgentDeviceAccess = true;
    providerHealthRefreshInterval = 120000;
    backgroundActivity = {
      schemaVersion = 1;
      profile = "custom";
      baseProfile = "balanced";
      overrides.providerHealthRefreshInterval = 120000;
    };
    defaultModelSelection = {
      instanceId = "claudeAgent";
      model = "claude-opus-5-5";
      options = [
        {
          id = "effort";
          value = "medium";
        }
      ];
    };
    storageCleanup = {
      worktreeAfterDays = 2;
      worktreeSettledAfterDays = 2;
      worktreeOnMerge = true;
      worktreeOnDelete = true;
      worktreeUnchanged = true;
    };
    providerInstances = {
      opencode = {
        driver = "opencode";
        enabled = true;
        usageAccess = "allowed";
      };
      antigravity = {
        driver = "antigravity";
        displayName = "Antigravity";
        enabled = true;
        usageAccess = "allowed";
      };
      claudeAgent = {
        driver = "claudeAgent";
        usageAccess = "allowed";
      };
      codex = {
        driver = "codex";
        enabled = false;
      };
    };
  };

  clientSettings = {
    notificationMode = "notifications-and-sound";
    inAppNotificationsEnabled = true;
    diffColorScheme = "red-green";
    chatWidth = "comfortable";
    effortDisplay = "label";
    loadBalancingEnabled = false;
    loadBalancingWeights = { };
    appearanceContrast = 200;
    panelAnimationDurationMs = 0;
    browserDefaultViewport = {
      _tag = "fill";
    };
    browserDefaultZoomFactor = 1;
    browserDefaultAppearance = "system";
    browserRecordingFrameRate = 30;
    browserRecordingShowKeyPresses = false;
    browserRecordingShowMousePresses = false;
    browserLinkTarget = "system";
    browserSearchEngine = "duckduckgo";
    browserCustomSearchUrl = "";
    browserAutoShowFloatingPreview = true;
    browserProfiles = [ ];
    browserDefaultProfileId = "default";
    confirmQuit = "hold";
    confirmThreadArchive = false;
    confirmThreadDelete = true;
    confirmThreadUnpin = false;
    diffFilesCollapsed = true;
    diffIgnoreWhitespace = true;
    diffLayout = "stacked";
    environmentIdentificationMode = "artwork";
    glassOpacity = 80;
    fontSizeInterface = 16;
    fontSizePrompt = 14;
    fontSizeCode = 18;
    fontSizeTerminal = 18;
    fontFamilyCode = "GeistMono NFM";
    fontFamilyComposer = "";
    fontFamilySans = "";
    fontFamilyTerminal = "GeistMono NFM";
    fontSmoothing = true;
    persistComposerContextStrip = false;
    providerModelPreferences = { };
    pullRequestMergeMethodOverrides = { };
    pullRequestLinksOpenInApp = true;
    composerRichTextEnabled = true;
    sendShortcut = "enter";
    followUpBehavior = "steer";
    proactivePanelsEnabled = false;
    showSkillsInSlashMenu = true;
    boringSidebarEnabled = false;
    boringSidebarMultilineRows = false;
    toolCallVisibility = "showAll";
    threadDetailsUsageEnabled = false;
    threadDetailsItems = {
      usage = true;
      context = true;
    };
    sidebarWorkingShelfEnabled = true;
    sidebarProjectGroupingMode = "repository";
    sidebarProjectGroupingOverrides = { };
    sidebarProjectSortOrder = "updated_at";
    sidebarThreadSortOrder = "updated_at";
    timestampFormat = "locale";
    voiceMicrophone = "";
    voiceShortcutMode = "auto";
    speechLanguage = "auto";
    speechTranslateToEnglish = false;
    speechCustomWords = [ ];
    speechSilenceFiltering = true;
    speechRemoveFillerWords = true;
    speechPostProcessingPrompt = {
      mode = "default";
      customInstructions = "";
    };
    speechCorrectionWord = "";
    snapShotEnabled = false;
    snapShotIncludeAccessibility = true;
    snapShotShortcut = {
      kind = "both-shift-keys";
    };
    snapShotPlaySound = true;
    snapShotSound = "soft-pop";
    snapShotFlash = true;
    snapShotAnimations = true;
    wordWrap = true;
    mathRenderingEnabled = false;
  };

  cliproxyUrl = osConfig.cliproxy.url;
  cliproxyHost = lib.head (lib.splitString "/" (lib.last (lib.splitString "://" cliproxyUrl)));
  # managementKey is left out: the app keeps it in ~/.t3/userdata/secrets, and the merge preserves it.
  managedServerSettings =
    serverSettings
    // lib.optionalAttrs (cliproxyUrl != null) {
      usageLimitSources."cliproxy-${cliproxyHost}" = {
        kind = "cliproxy";
        label = "Saturn CLIProxy";
        url = cliproxyUrl;
        enabled = true;
      };
    };

  json = pkgs.formats.json { };
  merge = file: settings: ''
    f="$HOME/.t3/userdata/${file}"
    if [[ ! -v DRY_RUN ]]; then
      mkdir -p "$HOME/.t3/userdata"
      if [[ -s "$f" ]]; then
        tmp="$(mktemp "$f.XXXXXX")"
        ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$f" ${json.generate file settings} > "$tmp" || { rm -f "$tmp"; exit 1; }
        mv "$tmp" "$f"
      else
        install -m 600 ${json.generate file settings} "$f"
      fi
    fi
  '';
in
{
  home.activation.t3codeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${merge "settings.json" managedServerSettings}
    ${merge "client-settings.json" clientSettings}
  '';
}
