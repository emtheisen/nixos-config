{
  lib,
  pkgs,
  nixpkgs-channel,
  hostSpec,
  ...
}:

let
  devUsers = hostSpec.devUsers or [ hostSpec.username ];
  channelPkgs = import nixpkgs-channel {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
in
{
  virtualisation.docker.enable = true;

  users.users = lib.genAttrs devUsers (_: {
    extraGroups = [
      "docker"
      "wireshark"
    ];
  });

  services.postgresql = {
    enable = true;
    ensureDatabases = devUsers;
    ensureUsers = map (user: {
      name = user;
      ensureDBOwnership = true;
      ensureClauses.superuser = user == hostSpec.username;
    }) devUsers;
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

  environment.sessionVariables = {
    CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER = "clang";
    CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS = "-C link-arg=-fuse-ld=mold";
  };

  environment.systemPackages =
    (with pkgs; [
      # Editors (zed-editor managed in home-manager/editors.nix)
      neovim
      helix
      vscode

      # C/C++ Toolchains, Build Systems & Profilers
      gcc
      mold
      gdb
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

      # Shell/Nix Tooling & CLI Utilities (ripgrep, fd, nixd, nixfmt, shfmt in home-manager)
      fastfetch
      shellcheck
      hyperfine
      tokei

      # Rust
      rustup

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

      # Go
      go
      gopls
      delve
      golangci-lint
      gotools
      gomodifytags
      impl
    ])
    ++ (with channelPkgs; [
      # LLVM / Clang (from channel-cached nixpkgs to avoid multi-hour source builds)
      clang
      clang-tools

      # Haskell (from channel-cached nixpkgs to avoid multi-hour GHC source builds)
      ghc
      cabal-install
      stack
      haskell-language-server
    ]);
}
