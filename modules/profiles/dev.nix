{ pkgs, hostSpec, ... }:

let
  pgUsers = hostSpec.users or [ hostSpec.username ];
in
{
  virtualisation.docker.enable = true;

  services.postgresql = {
    enable = true;
    ensureDatabases = pgUsers;
    ensureUsers = map (user: {
      name = user;
      ensureDBOwnership = true;
      ensureClauses.superuser = user == hostSpec.username;
    }) pgUsers;
  };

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

    # Shell/Nix Tooling & CLI Utilities
    ripgrep
    fd
    fastfetch
    shellcheck
    shfmt
    hyperfine
    tokei
    nixd
    nixfmt

    # Erlang & Elixir
    erlang
    rebar3
    erlang-language-platform
    elixir
    elixir-ls

    # Haskell
    ghc
    cabal-install
    stack
    haskell-language-server
  ];
}
