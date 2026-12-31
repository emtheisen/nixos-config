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

  jupyterDesktop = lib.hiPrio (
    pkgs.makeDesktopItem {
      name = "jupyterlab";
      desktopName = "JupyterLab";
      genericName = "Interactive Notebook Environment";
      comment = "Browser-based interactive notebook IDE for Python, Rust, C/C++, Go, Haskell, Lua, Bash, and Wolfram Language";
      exec = "kitty --title JupyterLab -o remember_window_size=no -o initial_window_width=120c -o initial_window_height=36c jupyter-lab %f";
      icon = "jupyterlab";
      terminal = false;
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

    # Ensure Erlang Port Mapper Daemon (epmd) is running before starting distributed node
    epmd -daemon || true

    opened=0
    livebook start 2>&1 | while IFS= read -r line; do
      printf '%s\n' "$line"
      if [ "$opened" -eq 0 ]; then
        url="$(printf '%s\n' "$line" | grep -oE 'https?://[^ ]+' || true)"
        if [ -n "$url" ]; then
          opened=1
          xdg-open "$url" >/dev/null 2>&1 &
        fi
      fi
    done
  '';

  livebookDesktop = lib.hiPrio (
    pkgs.makeDesktopItem {
      name = "livebook";
      desktopName = "Livebook";
      genericName = "Elixir & Erlang Interactive Notebook";
      comment = "Interactive code notebook IDE for Elixir, Erlang, and Python";
      exec = "kitty --title Livebook -o remember_window_size=no -o initial_window_width=120c -o initial_window_height=36c livebook-open %f";
      icon = "livebook";
      terminal = false;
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
    jupyterDesktop
    pkgs.livebook
    livebookLauncher
    livebookIcon
    livebookDesktop
  ];
}
