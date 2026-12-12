{ config, pkgs, lib, nixos-raspberrypi, ... }:

{
  imports = [
    # Upstream RPi5 base hardware profiles
    nixos-raspberrypi.nixosModules.raspberry-pi-5.base
    nixos-raspberrypi.nixosModules.raspberry-pi-5.page-size-16k
    nixos-raspberrypi.nixosModules.raspberry-pi-5.display-vc4
    
    # Pre-configured stylized terminal support from the flake input
    "${nixos-raspberrypi}/modules/nice-looking-console.nix"
    
    # Local System Definitions
    ./hardware-configuration.nix
    ./rpi5-hardware.nix

    # Reusable Global Profiles
    ../../modules/core.nix
    ../../modules/users-stub.nix
  ];

  networking.hostName = "capybara";
  time.timeZone = "America/New_York";

  # Hardware Execution Settings
  boot.loader.raspberry-pi.bootloader = "kernel";
  boot.tmp.useTmpfs = true;

  # Auto-tag generation based on system kernel generation updates
  system.nixos.tags = let
    cfg = config.boot.loader.raspberry-pi;
  in [
    "raspberry-pi-${cfg.variant}"
    cfg.bootloader
    config.boot.kernelPackages.kernel.version
  ];
}
