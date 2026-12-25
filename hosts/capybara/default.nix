{
  config,
  pkgs,
  lib,
  nixos-raspberrypi,
  hostSpec,
  ...
}:

{
  imports = [
    # Upstream RPi5 base hardware profiles
    nixos-raspberrypi.nixosModules.raspberry-pi-5.base
    nixos-raspberrypi.nixosModules.raspberry-pi-5.page-size-16k
    nixos-raspberrypi.nixosModules.raspberry-pi-5.display-vc4
    "${nixos-raspberrypi}/modules/nice-looking-console.nix"

    # Host-specific kernel initrd modules & reusable Btrfs/LUKS/LVM disko layout
    ./hardware-configuration.nix
    ../../modules/hardware/btrfs-luks-disko.nix

    # Reusable hardware & system modules
    ../../modules/hardware/rpi5.nix
    ../../modules/common/nix.nix
    ../../modules/common/security.nix
    ../../modules/common/network.nix
    ../../modules/common/users.nix
    ../../modules/common/impermanence.nix
    ../../modules/desktop/plasma.nix
    ../../modules/profiles/dev.nix
    ../../modules/profiles/jupyter.nix
  ]
  ++ lib.optional (builtins.pathExists /persist/wolfram-rpi.nix) /persist/wolfram-rpi.nix;

  time.timeZone = hostSpec.timeZone;

  nix.registry.${hostSpec.hostName} = {
    from = {
      id = hostSpec.hostName;
      type = "indirect";
    };
    to = {
      path = hostSpec.flakeDir;
      type = "path";
    };
  };

  # Boot & ZRAM tuning for 16K page-size kernel
  boot.loader.raspberry-pi.bootloader = "kernel";
  boot.tmp.useTmpfs = true;
  boot.kernel.sysctl."vm.swappiness" = 180;

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 100;
  };

  # Filesystem maintenance
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
    fileSystems = [ "/" ];
  };

  services.fstrim.enable = true;
  systemd.services.fstrim.serviceConfig.ExecStartPre = [
    "-+${pkgs.coreutils}/bin/stat /boot/. /boot/firmware/."
  ];

  # BTRFS snapshotting
  services.btrbk.instances.local = {
    onCalendar = "hourly";
    settings = {
      timestamp_format = "long";
      snapshot_preserve_min = "2d";
      snapshot_preserve = "24h 7d 4w";
      volume."/" = {
        snapshot_dir = "/.snapshot";
        subvolume = {
          home = { };
          persist = { };
        };
      };
    };
  };

  # Auto-tag generation based on system kernel updates
  system.nixos.tags =
    let
      cfg = config.boot.loader.raspberry-pi;
    in
    [
      "raspberry-pi-${cfg.variant}"
      cfg.bootloader
      config.boot.kernelPackages.kernel.version
    ];

  system.stateVersion = "26.05";
}
