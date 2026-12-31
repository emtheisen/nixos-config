{
  pkgs,
  lib,
  nixpkgs-channel,
  ...
}:

let
  channelPkgs = import nixpkgs-channel {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  jupyterPython = pkgs.python3.withPackages (
    ps: with ps; [
      jupyterlab
      ipykernel
      ipywidgets
      bash-kernel
      lupa
      numpy
      scipy
      matplotlib
      pandas
      sympy
    ]
  );

  bashJupyterKernel = lib.hiPrio (
    pkgs.runCommand "bash-jupyter-kernel" { } ''
      mkdir -p $out/share/jupyter/kernels/bash
      cat > $out/share/jupyter/kernels/bash/kernel.json << EOF
      {
        "argv": [
          "${jupyterPython}/bin/python3",
          "-c",
          "import sys, pexpect; orig = pexpect.spawn; pexpect.spawn = lambda cmd, args=[], **kw: orig(cmd, ['--norc', '--noprofile'] + [a for a in args if a != '--rcfile' and not a.endswith('bashrc.sh')], **kw); from ipykernel.kernelapp import IPKernelApp; from bash_kernel.kernel import BashKernel; IPKernelApp.launch_instance(kernel_class=BashKernel)",
          "-f",
          "{connection_file}"
        ],
        "display_name": "Bash",
        "language": "bash",
        "interrupt_mode": "signal"
      }
      EOF
    ''
  );

  haskellJupyterKernel = pkgs.runCommand "haskell-jupyter-kernel" { } ''
    mkdir -p $out/share/jupyter/kernels/haskell
    cat > $out/share/jupyter/kernels/haskell/kernel.json << EOF
    {
      "argv": [
        "${channelPkgs.ihaskell}/bin/ihaskell",
        "kernel",
        "{connection_file}",
        "+RTS",
        "-M3g",
        "-N2",
        "-RTS"
      ],
      "display_name": "Haskell",
      "language": "haskell",
      "interrupt_mode": "message",
      "env": {
        "PATH": "${
          lib.makeBinPath [
            channelPkgs.ghc
            channelPkgs.ihaskell
          ]
        }:/run/current-system/sw/bin"
      }
    }
    EOF
  '';

  goJupyterKernel = pkgs.runCommand "go-jupyter-kernel" { } ''
    mkdir -p $out/share/jupyter/kernels/gophernotes
    cat > $out/share/jupyter/kernels/gophernotes/kernel.json << EOF
    {
      "argv": [
        "${pkgs.gophernotes}/bin/gophernotes",
        "{connection_file}"
      ],
      "display_name": "Go",
      "language": "go",
      "interrupt_mode": "message",
      "env": {
        "PATH": "${
          lib.makeBinPath [
            pkgs.go
            pkgs.gcc
            pkgs.pkg-config
          ]
        }:/run/current-system/sw/bin"
      }
    }
    EOF
  '';

  rustJupyterKernel = pkgs.runCommand "rust-jupyter-kernel" { } ''
    mkdir -p $out/share/jupyter/kernels/rust
    cat > $out/share/jupyter/kernels/rust/kernel.json << EOF
    {
      "argv": [
        "/home/etheisen/.cargo/bin/evcxr_jupyter",
        "--control_file",
        "{connection_file}"
      ],
      "display_name": "Rust",
      "language": "rust",
      "interrupt_mode": "message",
      "env": {
        "PATH": "${
          lib.makeBinPath [
            pkgs.rustc
            pkgs.cargo
            pkgs.gcc
            pkgs.pkg-config
            pkgs.coreutils
          ]
        }",
        "CARGO_HOME": "/tmp/evcxr-cargo",
        "CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER": "${pkgs.gcc}/bin/cc",
        "CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER": "${pkgs.gcc}/bin/cc",
        "CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS": "",
        "CARGO_BUILD_RUSTFLAGS": "",
        "CARGO_ENCODED_RUSTFLAGS": "",
        "RUSTFLAGS": ""
      }
    }
    EOF
  '';

  luaKernelScript = pkgs.writeText "lua-kernel.py" ''
    import io
    from ipykernel.kernelbase import Kernel
    from lupa import LuaRuntime, LuaError

    class LuaJupyterKernel(Kernel):
        implementation = "lua_kernel"
        implementation_version = "1.0"
        language = "lua"
        language_version = "5.5"
        language_info = {
            "name": "lua",
            "mimetype": "text/x-lua",
            "file_extension": ".lua",
        }
        banner = "Lua 5.5 Jupyter Kernel"

        def __init__(self, **kwargs):
            super().__init__(**kwargs)
            self._out = io.StringIO()
            self.lua = LuaRuntime(unpack_returned_tuples=True)
            self.lua.globals().print = self._lua_print
            self.lua.globals().display_html = self._lua_display_html
            self.lua.globals().display_svg = self._lua_display_svg

        def _lua_print(self, *args):
            self._out.write("\t".join(str(a) for a in args) + "\n")

        def _lua_display_html(self, html):
            self.send_response(
                self.iopub_socket,
                "display_data",
                {"data": {"text/html": str(html)}, "metadata": {}},
            )

        def _lua_display_svg(self, svg):
            self.send_response(
                self.iopub_socket,
                "display_data",
                {"data": {"image/svg+xml": str(svg)}, "metadata": {}},
            )

        def do_execute(
            self, code, silent, store_history=True, user_expressions=None, allow_stdin=False
        ):
            self._out = io.StringIO()
            stripped = code.strip()
            if not stripped:
                return {
                    "status": "ok",
                    "execution_count": self.execution_count,
                    "payload": [],
                    "user_expressions": {},
                }

            try:
                try:
                    result = self.lua.eval(stripped)
                except LuaError:
                    self.lua.execute(stripped)
                    result = None

                stdout = self._out.getvalue()
                if not silent:
                    if stdout:
                        self.send_response(
                            self.iopub_socket, "stream", {"name": "stdout", "text": stdout}
                        )
                    if result is not None:
                        self.send_response(
                            self.iopub_socket,
                            "execute_result",
                            {
                                "execution_count": self.execution_count,
                                "data": {
                                    "text/plain": repr(result) if isinstance(result, str) else str(result)
                                },
                                "metadata": {},
                            },
                        )
                return {
                    "status": "ok",
                    "execution_count": self.execution_count,
                    "payload": [],
                    "user_expressions": {},
                }
            except Exception as exc:
                if not silent:
                    self.send_response(
                        self.iopub_socket,
                        "error",
                        {"ename": type(exc).__name__, "evalue": str(exc), "traceback": [str(exc)]},
                    )
                return {
                    "status": "error",
                    "ename": type(exc).__name__,
                    "evalue": str(exc),
                    "traceback": [str(exc)],
                }

    if __name__ == "__main__":
        from ipykernel.kernelapp import IPKernelApp

        IPKernelApp.launch_instance(kernel_class=LuaJupyterKernel)
  '';

  luaJupyterKernel = pkgs.writeTextDir "share/jupyter/kernels/lua/kernel.json" (
    builtins.toJSON {
      argv = [
        "${jupyterPython}/bin/python3"
        "${luaKernelScript}"
        "-f"
        "{connection_file}"
      ];
      display_name = "Lua";
      language = "lua";
      interrupt_mode = "signal";
    }
  );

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

  streamUrlForwarder = pkgs.writeText "stream-url-forwarder.py" ''
    import os
    import re
    import subprocess
    import sys

    pattern = re.compile(sys.argv[1].encode())
    opener = sys.argv[2]
    fifo_path = sys.argv[3]
    app_id = sys.argv[4] if len(sys.argv) > 4 else ""

    opened = False
    buf = b""

    with open(fifo_path, "rb", buffering=0) as fd:
        while True:
            chunk = os.read(fd.fileno(), 1024)
            if not chunk:
                break
            os.write(1, chunk)
            if not opened:
                buf = (buf + chunk)[-4096:]
                m = pattern.search(buf)
                if m:
                    opened = True
                    cmd = [opener, m.group(0).decode()]
                    if app_id:
                        cmd.append(app_id)
                    subprocess.Popen(cmd)
  '';

  jupyterIcon = pkgs.runCommand "jupyter-icon" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    cat > $out/share/icons/hicolor/scalable/apps/jupyterlab.svg << 'EOF'
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
      <rect width="128" height="128" rx="28" fill="#1a1b26"/>
      <path d="M26 52c10-20 66-20 76 0-12-10-64-10-76 0z" fill="#f37626"/>
      <path d="M26 76c10 20 66 20 76 0-12 10-64 10-76 0z" fill="#f37626"/>
      <circle cx="96" cy="30" r="7" fill="#7aa2f7"/>
      <circle cx="32" cy="98" r="9" fill="#f37626"/>
      <circle cx="28" cy="34" r="5" fill="#9ece6a"/>
    </svg>
    EOF
  '';

  jupyterLauncher = pkgs.writeShellScriptBin "jupyter-open" ''
    if [ "$#" -eq 0 ] && ${pkgs.procps}/bin/pgrep -f "${jupyterPython}/bin/python.*jupyter-lab" >/dev/null 2>&1; then
      for win in $(${pkgs.kdotool}/bin/kdotool search --name "JupyterLab" 2>/dev/null || true); do
        ${pkgs.kdotool}/bin/kdotool windowactivate "$win" 2>/dev/null || true
      done
      exit 0
    fi

    fifo="$(mktemp -u)"
    mkfifo "$fifo"
    reader_pid=""

    cleanup() {
      trap - EXIT HUP TERM
      for win in $(${pkgs.kdotool}/bin/kdotool search --class "jupyterlab" 2>/dev/null || true); do
        ${pkgs.kdotool}/bin/kdotool windowclose "$win" 2>/dev/null || true
      done
      [ -n "$reader_pid" ] && kill "$reader_pid" 2>/dev/null || true
      for kpid in $(${pkgs.procps}/bin/pgrep -f "share/jupyter/runtime/kernel-" 2>/dev/null || true); do
        ${pkgs.procps}/bin/pkill -KILL -P "$kpid" 2>/dev/null || true
        kill -KILL "$kpid" 2>/dev/null || true
      done
      for pid in $(${pkgs.procps}/bin/pgrep -f "${jupyterPython}/bin/python.*jupyter-lab" 2>/dev/null || true); do
        ${pkgs.procps}/bin/pkill -KILL -P "$pid" 2>/dev/null || true
        kill -TERM "$pid" 2>/dev/null || true
      done
      rm -f "$fifo"
    }
    trap "" INT
    trap cleanup EXIT HUP TERM

    # Show native Plasma startup notification until the browser window maps
    (
      notif_id="$(${pkgs.libnotify}/bin/notify-send --print-id --icon=jupyterlab --app-name="JupyterLab" --expire-time=15000 "JupyterLab" "Starting JupyterLab..." 2>/dev/null || true)"
      if [ -n "$notif_id" ]; then
        for _ in $(seq 1 60); do
          console_win="$(${pkgs.kdotool}/bin/kdotool search --name "JupyterLab Console" 2>/dev/null | head -n 1 || true)"
          ready=0
          for win in $(${pkgs.kdotool}/bin/kdotool search --name "JupyterLab" 2>/dev/null || true); do
            if [ "$win" != "$console_win" ]; then
              ready=1
              break
            fi
          done
          [ "$ready" -eq 1 ] && break
          sleep 0.25
        done
        ${pkgs.glib}/bin/gdbus call --session \
          --dest org.freedesktop.Notifications \
          --object-path /org/freedesktop/Notifications \
          --method org.freedesktop.Notifications.CloseNotification \
          "$notif_id" >/dev/null 2>&1 || true
      fi
    ) &

    # Minimize the Foot console window once it maps so only the browser opens on top
    (
      for _ in $(seq 1 20); do
        console_win="$(${pkgs.kdotool}/bin/kdotool search --name "JupyterLab Console" 2>/dev/null | head -n 1 || true)"
        if [ -n "$console_win" ]; then
          ${pkgs.kdotool}/bin/kdotool windowminimize "$console_win" 2>/dev/null || true
          break
        fi
        sleep 0.15
      done
    ) &

    ${jupyterPython}/bin/python3 "${streamUrlForwarder}" \
      'http://localhost:[0-9]+/lab\?token=[a-zA-Z0-9]+' \
      "${openNewBrowserWindow}/bin/open-new-browser-window" \
      "$fifo" \
      "jupyterlab" &
    reader_pid=$!

    ${jupyterPython}/bin/jupyter-lab --no-browser "$@" >"$fifo" 2>&1
  '';

  jupyterDesktop = lib.hiPrio (
    pkgs.makeDesktopItem {
      name = "jupyterlab";
      desktopName = "JupyterLab";
      genericName = "Interactive Notebook Environment";
      comment = "Browser-based interactive notebook IDE for Python, Rust, C/C++, Go, Haskell, Lua, Bash, and Wolfram Language";
      exec = "${pkgs.writeShellScript "jupyter-desktop-entry" ''
        if [ "$#" -eq 0 ] && ${pkgs.procps}/bin/pgrep -f "${jupyterPython}/bin/python.*jupyter-lab" >/dev/null 2>&1; then
          for win in $(${pkgs.kdotool}/bin/kdotool search --name "JupyterLab" 2>/dev/null || true); do
            ${pkgs.kdotool}/bin/kdotool windowactivate "$win" 2>/dev/null || true
          done
          exit 0
        fi
        exec ${pkgs.foot}/bin/foot --app-id=jupyterlab --title="JupyterLab Console" --window-size-chars=120x36 ${jupyterLauncher}/bin/jupyter-open "$@"
      ''} %f";
      icon = "jupyterlab";
      terminal = false;
      startupNotify = true;
      mimeTypes = [ "application/x-ipynb+json" ];
      categories = [
        "Development"
        "Science"
        "Education"
      ];
    }
  );

  livebookIcon = pkgs.runCommand "livebook-icon" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    cat > $out/share/icons/hicolor/scalable/apps/livebook.svg << 'EOF'
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
      <rect width="128" height="128" rx="28" fill="#1e293b"/>
      <path d="M40 28h36c13.255 0 24 10.745 24 24v24c0 13.255-10.745 24-24 24H40V28z" fill="#3b82f6"/>
      <path d="M40 28h16v72H40V28z" fill="#ec4899"/>
      <circle cx="72" cy="64" r="10" fill="#ffffff"/>
    </svg>
    EOF
  '';

  livebookLauncher = pkgs.writeShellScriptBin "livebook-open" ''
    export PATH="${
      lib.makeBinPath [
        pkgs.livebook
        pkgs.erlang
        pkgs.elixir
        pkgs.xdg-utils
        pkgs.gnugrep
      ]
    }:$PATH"

    if [ "$#" -eq 0 ] && ${pkgs.procps}/bin/pgrep -f "${pkgs.livebook}/bin/.*livebook" >/dev/null 2>&1; then
      for win in $(${pkgs.kdotool}/bin/kdotool search --name "Livebook" 2>/dev/null || true); do
        ${pkgs.kdotool}/bin/kdotool windowactivate "$win" 2>/dev/null || true
      done
      exit 0
    fi

    fifo="$(mktemp -u)"
    mkfifo "$fifo"
    reader_pid=""

    cleanup() {
      trap - EXIT HUP TERM
      for win in $(${pkgs.kdotool}/bin/kdotool search --class "livebook" 2>/dev/null || true); do
        ${pkgs.kdotool}/bin/kdotool windowclose "$win" 2>/dev/null || true
      done
      [ -n "$reader_pid" ] && kill "$reader_pid" 2>/dev/null || true
      for pid in $(${pkgs.procps}/bin/pgrep -f "${pkgs.livebook}/bin/.*livebook" 2>/dev/null || true); do
        ${pkgs.procps}/bin/pkill -KILL -P "$pid" 2>/dev/null || true
        kill -TERM "$pid" 2>/dev/null || true
      done
      rm -f "$fifo"
    }
    trap "" INT
    trap cleanup EXIT HUP TERM

    # Show native Plasma startup notification until the browser window maps
    (
      notif_id="$(${pkgs.libnotify}/bin/notify-send --print-id --icon=livebook --app-name="Livebook" --expire-time=15000 "Livebook" "Starting Livebook..." 2>/dev/null || true)"
      if [ -n "$notif_id" ]; then
        for _ in $(seq 1 60); do
          console_win="$(${pkgs.kdotool}/bin/kdotool search --name "Livebook Console" 2>/dev/null | head -n 1 || true)"
          ready=0
          for win in $(${pkgs.kdotool}/bin/kdotool search --name "Livebook" 2>/dev/null || true); do
            if [ "$win" != "$console_win" ]; then
              ready=1
              break
            fi
          done
          [ "$ready" -eq 1 ] && break
          sleep 0.25
        done
        ${pkgs.glib}/bin/gdbus call --session \
          --dest org.freedesktop.Notifications \
          --object-path /org/freedesktop/Notifications \
          --method org.freedesktop.Notifications.CloseNotification \
          "$notif_id" >/dev/null 2>&1 || true
      fi
    ) &

    # Minimize the Foot console window once it maps so only the browser opens on top
    (
      for _ in $(seq 1 20); do
        console_win="$(${pkgs.kdotool}/bin/kdotool search --name "Livebook Console" 2>/dev/null | head -n 1 || true)"
        if [ -n "$console_win" ]; then
          ${pkgs.kdotool}/bin/kdotool windowminimize "$console_win" 2>/dev/null || true
          break
        fi
        sleep 0.15
      done
    ) &

    # Ensure Erlang Port Mapper Daemon (epmd) is running before starting distributed node
    epmd -daemon || true

    ${jupyterPython}/bin/python3 "${streamUrlForwarder}" \
      'https?://[^[:space:]]+' \
      "${openNewBrowserWindow}/bin/open-new-browser-window" \
      "$fifo" \
      "livebook" &
    reader_pid=$!

    ${pkgs.livebook}/bin/livebook start "$@" >"$fifo" 2>&1
  '';

  livebookDesktop = lib.hiPrio (
    pkgs.makeDesktopItem {
      name = "livebook";
      desktopName = "Livebook";
      genericName = "Elixir & Erlang Interactive Notebook";
      comment = "Interactive code notebook IDE for Elixir, Erlang, and Python";
      exec = "${pkgs.writeShellScript "livebook-desktop-entry" ''
        if [ "$#" -eq 0 ] && ${pkgs.procps}/bin/pgrep -f "${pkgs.livebook}/bin/.*livebook" >/dev/null 2>&1; then
          for win in $(${pkgs.kdotool}/bin/kdotool search --name "Livebook" 2>/dev/null || true); do
            ${pkgs.kdotool}/bin/kdotool windowactivate "$win" 2>/dev/null || true
          done
          exit 0
        fi
        exec ${pkgs.foot}/bin/foot --app-id=livebook --title="Livebook Console" --window-size-chars=120x36 ${livebookLauncher}/bin/livebook-open "$@"
      ''} %f";
      icon = "livebook";
      terminal = false;
      startupNotify = true;
      categories = [
        "Development"
        "Science"
        "Education"
      ];
    }
  );

in
{
  environment.sessionVariables = {
    JUPYTER_PATH = "/run/current-system/sw/share/jupyter";
    LIVEBOOK_OPEN = "true";
  };

  environment.systemPackages = [
    jupyterPython
    bashJupyterKernel
    pkgs.xeus-cpp
    haskellJupyterKernel
    goJupyterKernel
    rustJupyterKernel
    luaJupyterKernel
    pkgs.kdotool
    pkgs.libnotify
    openNewBrowserWindow
    jupyterIcon
    jupyterLauncher
    jupyterDesktop
    pkgs.livebook
    livebookLauncher
    livebookIcon
    livebookDesktop
  ];
}
