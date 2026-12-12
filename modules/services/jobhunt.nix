# Scope: Weekly job-hunt digest for the owner: Firecrawl search, tailored resumes, email to the owner only (NixOS) | Used by: saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.jobhunt;
  stateDir = "/var/lib/jobhunt";
  pkg = cfg.package;
  overlay = {
    candidate = {
      name = config.owner.fullName;
      email = config.owner.email;
    };
    paths = {
      resume = cfg.resumePath;
      state = "${stateDir}/jobhunt.sqlite";
      output = "${stateDir}/out";
    };
    llm = {
      base_url = cfg.llm.baseUrl;
      model = cfg.llm.model;
      thinking = cfg.llm.thinking;
    };
    smtp = {
      host = cfg.smtp.host;
      port = cfg.smtp.port;
      username = cfg.smtp.username;
      from = cfg.smtp.from;
      to = cfg.smtp.to;
      starttls = cfg.smtp.starttls;
    };
  };
  starter = pkgs.writeShellScript "jobhunt-run" ''
    set -eu
    export JOBHUNT_CONFIG=/etc/jobhunt/profile.toml
    export JOBHUNT_OVERLAY=/etc/jobhunt/overlay.json
    ${lib.optionalString (cfg.environmentFile == null) ''
      export JOBHUNT_FIRECRAWL_KEY_FILE="$CREDENTIALS_DIRECTORY/firecrawl-api-key"
      export JOBHUNT_DEEPSEEK_KEY_FILE="$CREDENTIALS_DIRECTORY/deepseek-api-key"
      export JOBHUNT_SMTP_PASSWORD_FILE="$CREDENTIALS_DIRECTORY/smtp-password"
    ''}
    exec ${lib.getExe pkg} run --mode "$1"
  '';
  serviceConfig = {
    Type = "oneshot";
    User = config.owner.username;
    Group = "users";
    StateDirectory = "jobhunt";
    StateDirectoryMode = "0700";
    WorkingDirectory = stateDir;
    TimeoutStartSec = "60min";
    Nice = 10;
    UMask = "0077";
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectSystem = "strict";
    ProtectHome = true;
    PrivateDevices = true;
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectControlGroups = true;
    RestrictSUIDSGID = true;
    LockPersonality = true;
    RestrictAddressFamilies = [
      "AF_INET"
      "AF_INET6"
      "AF_UNIX"
    ];
    Environment = [
      "HOME=${stateDir}"
      "XDG_CACHE_HOME=${stateDir}/cache"
    ];
  }
  // lib.optionalAttrs (cfg.resumePath != "${stateDir}/resume.tex") {
    # A resume outside the state directory has to be bound in: ProtectHome hides /home.
    BindReadOnlyPaths = [ cfg.resumePath ];
  }
  // lib.optionalAttrs (cfg.environmentFile != null) {
    EnvironmentFile = cfg.environmentFile;
  }
  // lib.optionalAttrs (cfg.environmentFile == null) {
    LoadCredential = [
      "firecrawl-api-key:${config.sops.secrets.firecrawl_api_key.path}"
      "deepseek-api-key:${config.sops.secrets.deepseek_api_key.path}"
      "smtp-password:${config.sops.secrets.jobhunt_smtp_password.path}"
    ];
  };
  mkService = mode: {
    description =
      if mode == "weekly" then "Job hunt weekly digest" else "Job hunt exceptional-match scan";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = serviceConfig // {
      ExecStart = "${starter} ${mode}";
    };
  };
in
{
  options.services.jobhunt = {
    enable = lib.mkEnableOption "the weekly job-hunt digest. It emails only the owner.";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../pkgs/jobhunt { };
      defaultText = "pkgs.callPackage ../../pkgs/jobhunt { }";
      description = "The jobhunt package.";
    };

    profileFile = lib.mkOption {
      type = lib.types.path;
      default = ../../pkgs/jobhunt/profile.toml;
      description = "Candidate profile and search filters. Edit the file and rebuild.";
    };

    resumePath = lib.mkOption {
      type = lib.types.str;
      default = "${stateDir}/resume.tex";
      description = "LaTeX resume. Copy it into place; it is not stored in this repo.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Optional EnvironmentFile instead of sops credentials.
        It may set JOBHUNT_FIRECRAWL_KEY, JOBHUNT_DEEPSEEK_KEY and JOBHUNT_SMTP_PASSWORD.
      '';
    };

    llm.baseUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://api.deepseek.com";
      description = "OpenAI-compatible API origin, without /chat/completions.";
    };

    llm.model = lib.mkOption {
      type = lib.types.str;
      default = "deepseek-flash";
      description = "Model name. deepseek-flash is served by DeepSeek-V4.1-Flash.";
    };

    llm.thinking = lib.mkOption {
      type = lib.types.enum [
        "disabled"
        "enabled"
      ];
      default = "disabled";
      description = "DeepSeek thinking mode. Disabled keeps replies as JSON or LaTeX rather than a reasoning trace.";
    };

    smtp.host = lib.mkOption {
      type = lib.types.str;
      default = "smtp.gmail.com";
    };

    smtp.port = lib.mkOption {
      type = lib.types.port;
      default = 587;
    };

    smtp.username = lib.mkOption {
      type = lib.types.str;
      default = config.owner.email;
      defaultText = "config.owner.email";
    };

    smtp.from = lib.mkOption {
      type = lib.types.str;
      default = config.owner.email;
      defaultText = "config.owner.email";
    };

    smtp.to = lib.mkOption {
      type = lib.types.str;
      default = config.owner.email;
      defaultText = "config.owner.email";
      description = "The only address the digest is sent to.";
    };

    smtp.starttls = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };

    weeklyCalendar = lib.mkOption {
      type = lib.types.str;
      default = "Mon *-*-* 08:00:00";
      description = "systemd OnCalendar for the digest, in the host time zone. On saturn that is Monday 08:00 IST.";
    };

    exceptionalScan.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Run a more frequent scan that emails only when a role scores at or above alerts.exceptional_min in the profile.";
    };

    exceptionalScan.calendar = lib.mkOption {
      type = lib.types.str;
      default = "*-*-* 07:30:00";
      description = "systemd OnCalendar for the exceptional scan. Ignored while exceptionalScan.enable is false.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.smtp.to != "";
        message = "services.jobhunt.smtp.to is the only address the digest may use, and it is empty.";
      }
    ];

    sops.secrets.firecrawl_api_key = lib.mkIf (cfg.environmentFile == null) {
      owner = config.owner.username;
      mode = "0400";
    };
    sops.secrets.deepseek_api_key = lib.mkIf (cfg.environmentFile == null) {
      owner = config.owner.username;
      mode = "0400";
    };
    sops.secrets.jobhunt_smtp_password = lib.mkIf (cfg.environmentFile == null) {
      owner = config.owner.username;
      mode = "0400";
    };

    environment.systemPackages = [ pkg ];
    environment.etc."jobhunt/profile.toml".source = cfg.profileFile;
    environment.etc."jobhunt/overlay.json".text = builtins.toJSON overlay;

    systemd.services.jobhunt-weekly = mkService "weekly";
    systemd.services.jobhunt-scan = mkService "exceptional";

    systemd.timers.jobhunt-weekly = {
      description = "Monday morning job hunt digest";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.weeklyCalendar;
        Persistent = true;
        Unit = "jobhunt-weekly.service";
      };
    };

    systemd.timers.jobhunt-scan = lib.mkIf cfg.exceptionalScan.enable {
      description = "Job hunt scan for exceptional matches";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.exceptionalScan.calendar;
        Persistent = true;
        Unit = "jobhunt-scan.service";
      };
    };
  };
}
