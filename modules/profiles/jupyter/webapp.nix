{ pkgs, lib }:

let
  webappUserJs = pkgs.writeText "webapp-user.js" ''
    user_pref("browser.shell.checkDefaultBrowser", false);
    user_pref("browser.startup.homepage_override.mstone", "ignore");
    user_pref("browser.startup.page", 0);
    user_pref("browser.sessionstore.resume_from_crash", false);
    user_pref("browser.aboutwelcome.enabled", false);
    user_pref("trailhead.firstrun.didSeeAboutWelcome", true);
    user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
    user_pref("browser.tabs.inTitlebar", 0);
  '';

  webappUserChrome = pkgs.writeText "webapp-userChrome.css" ''
    #TabsToolbar,
    #nav-bar,
    #PersonalToolbar {
      visibility: collapse !important;
    }
  '';

  openNewBrowserWindow = pkgs.writeShellScriptBin "open-new-browser-window" ''
    url="$1"
    app_id="''${2:-}"
    if [ -n "$app_id" ]; then
      profile_dir="$HOME/.local/state/webapp-$app_id"
      mkdir -p "$profile_dir/chrome"
      install -m 0644 "${webappUserJs}" "$profile_dir/user.js"
      install -m 0644 "${webappUserChrome}" "$profile_dir/chrome/userChrome.css"
      rm -rf "$profile_dir/sessionstore-backups" "$profile_dir/sessionstore.jsonlz4"
      exec firefox --no-remote --profile "$profile_dir" --name "$app_id" --class "$app_id" --new-window "$url" >/dev/null 2>&1 &
      exit 0
    fi
    exec firefox --new-window "$url" >/dev/null 2>&1 &
  '';

  mkWebapp =
    {
      name,
      binName,
      desktopName,
      genericName,
      comment,
      processPattern,
      urlRegex,
      startCmd,
      preStart ? "",
      extraCleanup ? "",
      extraEnv ? "",
      mimeTypes ? [ ],
      categories ? [
        "Development"
        "Science"
        "Education"
      ],
    }:
    let
      launcher = pkgs.writeShellScriptBin binName ''
        ${extraEnv}

        if [ "$#" -eq 0 ] && ${pkgs.procps}/bin/pgrep -f ${lib.escapeShellArg processPattern} >/dev/null 2>&1; then
          for win in $(${pkgs.kdotool}/bin/kdotool search --name ${lib.escapeShellArg desktopName} 2>/dev/null || true); do
            ${pkgs.kdotool}/bin/kdotool windowactivate "$win" 2>/dev/null || true
          done
          exit 0
        fi

        notif_id="$(${pkgs.libnotify}/bin/notify-send --print-id --icon=${name} --app-name=${lib.escapeShellArg desktopName} --expire-time=15000 ${lib.escapeShellArg desktopName} "Starting ${desktopName} server..." 2>/dev/null || true)"
        log_file="''${XDG_RUNTIME_DIR:-/tmp}/${name}.log"
        : > "$log_file"
        server_pid=""

        close_notif() {
          if [ -n "$notif_id" ]; then
            ${pkgs.glib}/bin/gdbus call --session \
              --dest org.freedesktop.Notifications \
              --object-path /org/freedesktop/Notifications \
              --method org.freedesktop.Notifications.CloseNotification \
              "$notif_id" >/dev/null 2>&1 || true
            notif_id=""
          fi
        }

        cleanup() {
          trap - EXIT HUP TERM
          close_notif
          for win in $(${pkgs.kdotool}/bin/kdotool search --class ${lib.escapeShellArg name} 2>/dev/null || true); do
            ${pkgs.kdotool}/bin/kdotool windowclose "$win" 2>/dev/null || true
          done
          ${extraCleanup}
          if [ -n "$server_pid" ]; then
            ${pkgs.procps}/bin/pkill -KILL -P "$server_pid" 2>/dev/null || true
            kill -TERM "$server_pid" 2>/dev/null || true
          fi
          for pid in $(${pkgs.procps}/bin/pgrep -f ${lib.escapeShellArg processPattern} 2>/dev/null || true); do
            ${pkgs.procps}/bin/pkill -KILL -P "$pid" 2>/dev/null || true
            kill -TERM "$pid" 2>/dev/null || true
          done
          rm -f "$log_file"
        }
        trap cleanup EXIT HUP TERM

        ${preStart}
        ${startCmd} "$@" >"$log_file" 2>&1 &
        server_pid=$!

        url=""
        for _ in $(seq 1 80); do
          url="$(${pkgs.gnugrep}/bin/grep -oE ${lib.escapeShellArg urlRegex} "$log_file" 2>/dev/null | head -n 1 || true)"
          [ -n "$url" ] && break
          if ! kill -0 "$server_pid" 2>/dev/null; then
            cat "$log_file" >&2
            exit 1
          fi
          sleep 0.2
        done

        if [ -z "$url" ]; then
          cat "$log_file" >&2
          exit 1
        fi

        ${openNewBrowserWindow}/bin/open-new-browser-window "$url" ${lib.escapeShellArg name}
        ${pkgs.foot}/bin/foot --app-id=${name} --title="${desktopName} Console" --window-size-chars=120x36 sh -c 'trap "" INT; exec tail -n +1 -f "$1"' _ "$log_file" >/dev/null 2>&1 &

        console_win=""
        for _ in $(seq 1 20); do
          console_win="$(${pkgs.kdotool}/bin/kdotool search --name "${desktopName} Console" 2>/dev/null | head -n 1 || true)"
          if [ -n "$console_win" ]; then
            ${pkgs.kdotool}/bin/kdotool windowminimize "$console_win" 2>/dev/null || true
            break
          fi
          sleep 0.1
        done
        for _ in $(seq 1 40); do
          browser_ready=0
          for win in $(${pkgs.kdotool}/bin/kdotool search --name ${lib.escapeShellArg desktopName} 2>/dev/null || true); do
            if [ "$win" != "$console_win" ]; then
              browser_ready=1
              break
            fi
          done
          [ "$browser_ready" -eq 1 ] && break
          sleep 0.25
        done
        close_notif

        while kill -0 "$server_pid" 2>/dev/null; do
          sleep 1
          if ! ${pkgs.procps}/bin/pgrep -f "webapp-${name}" >/dev/null 2>&1; then
            break
          fi
        done
      '';

      desktopItem = lib.hiPrio (
        pkgs.makeDesktopItem {
          inherit
            name
            desktopName
            genericName
            comment
            mimeTypes
            categories
            ;
          exec = "${launcher}/bin/${binName} %f";
          icon = name;
          terminal = false;
          startupNotify = true;
          startupWMClass = name;
          extraConfig = {
            SingleMainWindow = "true";
          };
        }
      );
    in
    {
      inherit launcher desktopItem;
    };
in
{
  inherit openNewBrowserWindow mkWebapp;
}
