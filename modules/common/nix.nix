{ pkgs, ... }:

{
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      max-jobs = 2;
      cores = 4;

      extra-substituters = [
        ("https://" + "nixos-raspberrypi.cachix.org")
      ];
      extra-trusted-public-keys = [
        "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      ];
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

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

  # Enable nh pointing to your user-owned flake repo
  programs.nh = {
    enable = true;
    flake = "/home/etheisen/nixos-config";
  };

  # Run dynamically linked precompiled binaries smoothly
  programs.nix-ld.enable = true;

  # Enable bash completion
  programs.bash.completion.enable = true;

  # Enable fish shell
  programs.fish.enable = true;

  # Core system, POSIX/UNIX, & storage utilities
  environment.systemPackages = with pkgs; [
    man-pages
    man-pages-posix
    cachix
    cryptsetup
    lvm2_vdo
    e2fsprogs
    compsize
    parted
    timeshift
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
    unzip
    zip
    p7zip
    xz
    zstd
  ];
}
