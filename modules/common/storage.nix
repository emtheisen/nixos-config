{
  lib,
  pkgs,
  hostSpec,
  ...
}:

let
  # Full monitoring + weekly short / monthly long self-tests (for native PCIe NVMe / SATA)
  nativeSmartdOptions = "-a -o on -S on -s (S/../../7/02|L/../01/6/03)";

  # Attribute & error-log monitoring without self-tests (USB-NVMe bridges block NVMe cmd 0x14)
  bridgeSmartdOptions = "-a -o on -S on";

  deviceType = hostSpec.smartdDeviceType or null;
  hasExplicitDeviceType = deviceType != null;
in
{
  # Drive health monitoring (NVMe, SATA, & supported USB bridges)
  services.smartd = {
    enable = true;
    autodetect = true;
    defaults.autodetected = nativeSmartdOptions;
    extraOptions = [
      "--savestates=/var/lib/smartmontools/smartd."
      "--attributelog=/var/lib/smartmontools/attrlog."
    ];
    devices = lib.optionals hasExplicitDeviceType [
      {
        device = hostSpec.diskDevice;
        options = "-d ${deviceType} ${bridgeSmartdOptions}";
      }
    ];
  };

  systemd.services.smartd.serviceConfig.StateDirectory = "smartmontools";

  # Periodic Btrfs scrub across the underlying pool
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
    fileSystems = [ "/" ];
  };

  # Periodic TRIM (triggers x-systemd.automount on /boot & /boot/firmware first)
  services.fstrim.enable = true;
  systemd.services.fstrim.serviceConfig.ExecStartPre = [
    "-+${pkgs.coreutils}/bin/stat /boot/. /boot/firmware/."
  ];

  # Hourly Btrfs snapshots of @home and @persist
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

  # Consolidated storage, encryption, volume, & filesystem utilities
  environment.systemPackages = with pkgs; [
    smartmontools # smartctl & smartd
    nvme-cli # NVMe namespace & SMART log inspection
    cryptsetup # LUKS encryption tools
    lvm2 # LVM volume management
    btrfs-progs # Btrfs subvolume, balance, scrub, & device stats
    compsize # Inspect actual Btrfs zstd compression ratios
    e2fsprogs # Ext2/3/4 utilities
    parted # Partition management
    gptfdisk # gdisk / sgdisk GPT partition utilities
    caligula # TUI disk imaging tool
  ];
}
