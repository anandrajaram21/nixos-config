# Scope: T3 Code settings through Home Manager's programs.t3code, merged into its files on every switch. A Home Manager module that t3code-mac, t3code-server and t3code-linux add; hosts don't import it. Adds a cliproxy usage-limit source when cliproxy.url is set (every platform) | Used by: mercury, uranus
{
  lib,
  osConfig,
  ...
}:

let
  serverSettings = {
    defaultTheme = "github-dark-colorblind";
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
    fontSizeInterface = 18;
    fontSizePrompt = 18;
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

  githubDarkColorblind = {
    version = 1;
    name = "GitHub Dark Colorblind";
    appearance = "dark";
    canvas = "#0d1117";
    accent = "#58a6ff";
    colors = {
      chrome = "#010409";
      sidebar = "#010409";
      surface = "#0d1117";
      surfaceRaised = "#161b22";
      surfaceOverlay = "#161b22";
      text = "#e6edf3";
      textMuted = "#8b949e";
      border = "#30363d";
      sidebarBorder = "#30363d";
      input = "#30363d";
      focus = "#1f6feb";
      accentForeground = "#ffffff";
      error = "#ec8e2c";
      warning = "#d29922";
      codeBackground = "#161b22";
      codeForeground = "#e6edf3";
      terminalBackground = "#0d1117";
      terminalForeground = "#c9d1d9";
      terminalCursor = "#58a6ff";
      terminalSelection = "#264f78";
    };
    variants.light = {
      canvas = "#ffffff";
      chrome = "#f6f8fa";
      sidebar = "#f6f8fa";
      surface = "#ffffff";
      surfaceRaised = "#f6f8fa";
      surfaceOverlay = "#ffffff";
      text = "#1f2328";
      textMuted = "#656d76";
      border = "#d0d7de";
      sidebarBorder = "#d0d7de";
      input = "#d0d7de";
      focus = "#0969da";
      accent = "#0969da";
      accentForeground = "#ffffff";
      error = "#bc4c00";
      warning = "#9a6700";
      codeBackground = "#f6f8fa";
      codeForeground = "#1f2328";
      terminalBackground = "#ffffff";
      terminalForeground = "#1f2328";
      terminalCursor = "#0969da";
      terminalSelection = "#b6e3ff";
    };
  };

  cliproxyUrl = osConfig.cliproxy.url;
  cliproxyHost = lib.head (lib.splitString "/" (lib.last (lib.splitString "://" cliproxyUrl)));
  # managementKey is left out: the app keeps it in ~/.t3/userdata/secrets, and the merge preserves it.
  managedServerSettings =
    serverSettings
    // lib.optionalAttrs (cliproxyUrl != null) {
      usageLimitSources."cliproxy-${cliproxyHost}" = {
        kind = "cliproxy";
        label = "CLIProxy";
        url = cliproxyUrl;
        enabled = true;
      };
    };
in
{
  programs.t3code = {
    enable = true;
    package = null;
    userSettings = managedServerSettings;
    inherit clientSettings;
    themes.github-dark-colorblind = githubDarkColorblind;
  };
}
