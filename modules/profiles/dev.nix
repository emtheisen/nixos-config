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

  environment.systemPackages = with pkgs; [
    neovim
    helix
    zed-editor
    vscode
    gcc
    gdb
    binutils
    pkg-config
    strace
    gnumake
    meson
    ninja
    flex
    bison
    autoconf
    automake
    m4
    texinfo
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
    postgresql
    ripgrep
    fd
    fastfetch
    nixd
    nixfmt
  ];
}
