{
  config,
  pkgs,
  lib,
  ...
}:

{
  nixpkgs.config.allowUnfree = true;

  nix = {
    settings = {
      extra-substituters = [
        "https://nixos-raspberrypi.cachix.org"
      ];
      extra-trusted-public-keys = [
        "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      max-jobs = 2;
      cores = 4;
      trusted-users = [ "@wheel" ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      libsecret
      glib
    ];
  };

  programs.nh = {
    enable = true;
    flake = "/home/etheisen/nixos-config";
  };

  # Core system & storage tools
  environment.systemPackages = with pkgs; [
    cachix
    cryptsetup
    lvm2_vdo
    e2fsprogs
    compsize
    parted
    timeshift
    pciutils
    btop
    file
    vim
    curl
    wget
    git
    rsync
    duplicity
  ];
}
