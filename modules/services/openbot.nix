# Scope: OpenBot server: runs the OpenBot agent workspace headless as the owner, used from its apps through openbot.run; no web UI or open port (NixOS) | Used by: saturn
{
  config,
  lib,
  pkgs,
  ...
}:

let
  version = "0.90.0";
  user = config.owner.username;

  contents = pkgs.appimageTools.extract {
    pname = "openbot";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/openbot-hub/openbot/releases/download/v${version}/OpenBot-${version}-x86_64.AppImage";
      hash = "sha256-c45ne5mdFVSW8IqEBQQyjz5Ik9U+TYE0zKJwMreWtJM=";
    };
    postExtract = ''
      rm -rf $out/resources/remote-desktop-runtime
    '';
  };
  hosting = "${contents}/resources/hosting";

  # dbus-daemon inside the FHS env finds no session config of its own.
  dbusSession = pkgs.writeText "openbot-dbus-session.conf" ''
    <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
     "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
    <busconfig>
      <type>session</type>
      <keep_umask/>
      <listen>unix:tmpdir=/tmp</listen>
      <auth>EXTERNAL</auth>
      <standard_session_servicedirs/>
      <servicedir>${pkgs.at-spi2-core}/share/dbus-1/services</servicedir>
      <servicedir>${pkgs.gnome-keyring}/share/dbus-1/services</servicedir>
      <policy context="default">
        <allow send_destination="*" eavesdrop="true"/>
        <allow eavesdrop="true"/>
        <allow own="*"/>
      </policy>
    </busconfig>
  '';

  # Follows the release's resources/hosting/openbot-container, with Nix paths.
  start = pkgs.writeShellScript "openbot-server-start" ''
    set -euo pipefail
    umask 077

    if [ "''${1:-}" != --in-session ]; then
      exec dbus-run-session --config-file=${dbusSession} -- "$0" --in-session
    fi

    rm -f "$XDG_RUNTIME_DIR/control.sock"
    Xvfb :90 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 &
    Xvfb :91 -screen 0 1280x800x24 -nolisten tcp -wr -noreset >/dev/null 2>&1 &
    export DISPLAY=:90 OPENBOT_AGENT_DISPLAY=:91
    for display in :90 :91; do
      for _ in $(seq 1 100); do
        xdpyinfo -display "$display" >/dev/null 2>&1 && break
        sleep 0.1
      done
      xdpyinfo -display "$display" >/dev/null 2>&1 || { echo "The virtual display $display did not start." >&2; exit 1; }
    done
    xsetroot -display :91 -cursor_name left_ptr || true
    (DISPLAY=:91 bash ${hosting}/openbot-desktop </dev/null &)

    state=$STATE_DIRECTORY
    mkdir -p "$state/keyrings"
    if [ ! -s "$state/keyring-password" ] && [ -e "$state/keyrings/login.keyring" ]; then
      echo "The keyring exists, but its password file $state/keyring-password is missing." >&2
      exit 1
    fi
    if [ ! -s "$state/keyring-password" ]; then
      temporary=$(mktemp "$state/keyring-password.XXXXXX")
      head -c 32 /dev/urandom | base64 | tr -d '\n' >"$temporary"
      mv -f "$temporary" "$state/keyring-password"
    fi
    printf login >"$state/keyrings/default"
    eval "$(XDG_DATA_HOME=$state gnome-keyring-daemon --unlock --components=secrets <"$state/keyring-password")"
    eval "$(XDG_DATA_HOME=$state gnome-keyring-daemon --start --components=secrets)"
    export GNOME_KEYRING_CONTROL

    chromium=()
    shm=$(df --output=size -k /dev/shm 2>/dev/null | tail -n 1 | tr -d ' ') || shm=0
    [ "''${shm:-0}" -ge 1048576 ] 2>/dev/null || chromium+=(--disable-dev-shm-usage)

    export OPENBOT_SERVER=1
    (bash ${hosting}/openbot-hosted-server --watchdog "$XDG_RUNTIME_DIR/openbot.pid" \
      "''${XDG_CONFIG_HOME:-$HOME/.config}/OpenBot" 30 20 </dev/null &)
    echo "$$" >"$XDG_RUNTIME_DIR/openbot.pid"
    exec ${contents}/openbot --password-store=gnome-libsecret "''${chromium[@]}"
  '';

  server = pkgs.buildFHSEnv (
    pkgs.appimageTools.defaultFhsEnvArgs
    // {
      pname = "openbot-server";
      inherit version;
      targetPkgs =
        p:
        pkgs.appimageTools.defaultFhsEnvArgs.targetPkgs p
        ++ (with p; [
          libsecret
          dbus
          gnome-keyring
          xorg-server
          xdpyinfo
          xsetroot
          at-spi2-core
          openbox
          lxterminal
          pcmanfm
          hsetroot
          dejavu_fonts
          liberation_ttf
          noto-fonts-color-emoji
          tlwg
          bubblewrap
          socat
          git
        ]);
      runScript = start;
      meta.license = lib.licenses.unfree;
    }
  );

  # The release's own CLI (status, login, logs); it talks to the service over /run/openbot/control.sock.
  cli = pkgs.writeShellScriptBin "openbot" ''
    export PATH=${
      lib.makeBinPath (
        with pkgs;
        [
          bash
          coreutils
          curl
          findutils
          gawk
          gnugrep
          gnused
          iproute2
          systemd
          util-linux
        ]
      )
    }:$PATH
    exec bash ${hosting}/openbot "$@"
  '';
in
{
  environment.systemPackages = [ cli ];
  allowedUnfreePackages = [ "openbot-server" ];

  # Agents run any command as the owner, with the owner's files, sign-ins and keys.
  systemd.services.openbot = {
    description = "OpenBot server";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [
      "/run/wrappers"
      "/etc/profiles/per-user/${user}"
      "/run/current-system/sw"
    ];
    environment.XDG_RUNTIME_DIR = "/run/openbot";
    serviceConfig = {
      User = user;
      WorkingDirectory = config.users.users.${user}.home;
      ExecStart = "${server}/bin/openbot-server";
      RuntimeDirectory = "openbot";
      RuntimeDirectoryMode = "0700";
      StateDirectory = "openbot";
      StateDirectoryMode = "0700";
      PrivateTmp = true;
      Restart = "always";
      RestartSec = 10;
      RestartPreventExitStatus = 78;
      TimeoutStopSec = 120;
      MemoryMax = "90%";
      OOMScoreAdjust = -500;
      OOMPolicy = "continue";
    };
  };
}
