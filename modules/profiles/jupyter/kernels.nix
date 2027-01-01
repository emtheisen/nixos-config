{
  pkgs,
  lib,
  channelPkgs,
  jupyterPython,
}:

let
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

  luaJupyterKernel = pkgs.writeTextDir "share/jupyter/kernels/lua/kernel.json" (
    builtins.toJSON {
      argv = [
        "${jupyterPython}/bin/python3"
        "${./lua-kernel.py}"
        "-f"
        "{connection_file}"
      ];
      display_name = "Lua";
      language = "lua";
      interrupt_mode = "signal";
    }
  );
in
{
  packages = [
    jupyterPython
    bashJupyterKernel
    pkgs.xeus-cpp
    haskellJupyterKernel
    goJupyterKernel
    rustJupyterKernel
    luaJupyterKernel
  ];
}
