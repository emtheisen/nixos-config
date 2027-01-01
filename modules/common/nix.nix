{ pkgs, hostSpec, ... }:

{
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      max-jobs = 1;
      cores = 4;

      allowed-users = [ "@wheel" ];
      trusted-users = [ "@wheel" ];

      extra-substituters = [
        "https://nixos-raspberrypi.cachix.org"
      ];
      extra-trusted-public-keys = [
        "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      ];
    };
  };

  environment.etc."nixos/flake.nix".text = ''
    {
      description = "Local stub forwarding /etc/nixos to user-managed nixos-config";

      inputs.main.url = "path:${hostSpec.flakeDir}";

      outputs = { main, ... }: main;
    }
  '';

  nixpkgs.config.allowUnfree = true;

  # Enable standard, GNU Info, & POSIX/Linux developer man pages (man 2, 3, 7)
  documentation = {
    enable = true;
    man = {
      enable = true;
      cache.enable = true;
    };
    info.enable = true;
    dev.enable = true;
  };

  # Enable nh pointing to your user-owned flake repo & handle weekly GC
  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      extraArgs = "--keep-since 30d --keep 5";
    };
    flake = hostSpec.flakeDir;
  };

  # Run dynamically linked precompiled binaries smoothly
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
      openssl
      # ...keep any existing libraries you already have here
    ];
  };

  programs.bash.completion.enable = true;
  programs.fish.enable = true;

  # Core system, POSIX/UNIX, & storage utilities
  environment.systemPackages = with pkgs; [
    man-pages
    man-pages-posix
    glib
    cachix
    cryptsetup
    #lvm2_vdo
    e2fsprogs
    compsize
    parted
    caligula
    pciutils
    usbutils
    psmisc
    lsof
    sysstat
    iotop
    btop
    tree
    jq
    yq-go
    bc
    time
    file
    vim
    curl
    wget
    git
    rsync
    duplicity
    cpio
    unzip
    zip
    p7zip
    xz
    zstd
    tmux
    screen
    (writeShellScriptBin "lsinitrd" ''
      set -euo pipefail
      initrd="$(readlink -f "''${1:-/run/current-system/initrd}")"
      {
        cpio -it --quiet < "$initrd" 2>/dev/null || true
        zstd -dc -f "$initrd" 2>/dev/null | cpio -it --quiet 2>/dev/null || true
      } | sort -u
    '')
  ];
}
