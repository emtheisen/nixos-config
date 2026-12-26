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
    watchman
    (rustPlatform.buildRustPackage rec {
      pname = "erlang-language-platform";
      version = "2026-01-15";

      src = fetchFromGitHub {
        owner = "WhatsApp";
        repo = "erlang-language-platform";
        rev = version;
        hash = "sha256-8mXBzhgdQW0VGHSHLXLNDtIjFoPDOLmq5t4b6z4CDcY=";
      };

      cargoHash = "sha256-uROezNtNtEFHJLkeu40v7Bpc7cHrM5q1KKyk2yo2K5w=";

      cargoBuildFlags = [
        "--package"
        "elp"
        "--no-default-features"
      ];

      preBuild = ''
        export HOME="$TMPDIR"
        export REBAR_OFFLINE=1
        touch "$TMPDIR/eqwalizer.jar"
        export ELP_EQWALIZER_PATH="$TMPDIR/eqwalizer.jar"
        mkdir -p ../eqwalizer/eqwalizer_support
      '';

      nativeBuildInputs = [
        rebar3
        pkg-config
        protobuf
      ];

      buildInputs = [
        openssl
        sqlite
      ];

      doCheck = false;
    })
    elixir
    elixir-ls

    # Haskell
    ghc
    cabal-install
    stack
    haskell-language-server
  ];
}
