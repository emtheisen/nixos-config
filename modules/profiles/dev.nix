{ pkgs, ... }:

{
  virtualisation.docker.enable = true;

  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark;
  };

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # Editors
    neovim
    helix
    zed-editor
    vscode

    # C/C++ Toolchains, Build Systems & Profilers
    gcc
    gdb
    clang-tools
    valgrind
    binutils
    pkg-config
    strace
    cmake
    gnumake
    meson
    ninja
    flex
    bison
    autoconf
    automake
    m4
    texinfo

    # Python & JavaScript
    nodejs
    (python3.withPackages (
      ps: with ps; [
        # Packaging & interactive REPL
        pip
        setuptools
        wheel
        ipython

        # Quick scripting, HTTP & data formats
        requests
        httpx
        pyyaml
        rich

        # Hardware, serial, SPI, I2C & system tasks
        pyserial
        spidev
        smbus2
        psutil
      ]
    ))
    uv
    ruff
    basedpyright

    # Databases, Shell/Nix Tooling & CLI Utilities
    postgresql
    ripgrep
    fd
    fastfetch
    shellcheck
    shfmt
    hyperfine
    tokei
    nixd
    nixfmt
  ];
}
