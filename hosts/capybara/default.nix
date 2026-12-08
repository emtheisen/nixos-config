{ config, pkgs, lib, nixos-raspberrypi, ... }:

{
  imports = [
    # Upstream RPi5 base configs
    nixos-raspberrypi.nixosModules.raspberry-pi-5.base
    nixos-raspberrypi.nixosModules.raspberry-pi-5.page-size-16k
    nixos-raspberrypi.nixosModules.raspberry-pi-5.display-vc4
    
    # Direct reference to the flake repository's console module
    "${nixos-raspberrypi}/modules/nice-looking-console.nix"
    
    # Local Host Configurations
    ./hardware-configuration.nix
    ./pi5-configtxt.nix

    # Shared Modules
    ../../modules/core.nix
    ../../modules/users-stub.nix
    
    # COMMENTED OUT TO PREVENT CONFLICT WITH NETWORKMANAGER IN CORE.NIX
    # ../../modules/network-config.nix
  ];

  networking.hostName = "capybara";
  time.timeZone = "America/New_York";

  # Host specific boot performance and properties
  boot.loader.raspberry-pi.bootloader = "kernel";
  boot.tmp.useTmpfs = true;

  # Custom system version labels
  system.nixos.tags = let
    cfg = config.boot.loader.raspberry-pi;
  in [
    "raspberry-pi-${cfg.variant}"
    cfg.bootloader
    config.boot.kernelPackages.kernel.version
  ];

  # Wi-Fi Regulatory Domain
  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom="US"
  '';

  # Udev rules for udisks
  services.udev.extraRules = ''
    ENV{ID_PART_ENTRY_SCHEME}=="gpt", \
      ENV{ID_PART_ENTRY_FLAGS}=="0x1", \
      ENV{UDISKS_IGNORE}="1"
  '';
}

