{
  pkgs,
  hostSpec,
  ...
}:

{
  # Drive health monitoring (NVMe, SATA, & supported USB bridges via drivedb)
  services.smartd = {
    enable = true;
    autodetect = true;
    extraOptions = [
      "--savestates=/var/lib/smartmontools/"
      "--attributelog=/var/lib/smartmontools/"
    ];
    # Weekly short self-test (Sunday 2 AM) & monthly long self-test (1st Saturday 3 AM)
    defaults.autodetected = "-a -o on -S on -s (S/../../7/02|L/../01/6/03)";
    # Bridges like Realtek RTL9220 support SMART health polling (-a) but block NVMe self-test (opcode 0x14)
    devices = map (device: {
      inherit device;
      options = "-d removable -a -o on -S on";
    }) (hostSpec.smartdNoSelfTestDevices or [ ]);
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
