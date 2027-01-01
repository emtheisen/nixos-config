{ impermanence, hostSpec, ... }:

let
  safeHost = builtins.replaceStrings [ "-" ] [ "_" ] hostSpec.hostName;
  luksName = hostSpec.luksName or "luks_${safeHost}";
  vgName = hostSpec.vgName or "vg_${safeHost}";
in
{
  imports = [
    impermanence.nixosModules.impermanence
  ];

  # Stage-1 systemd rollback of `@` to pristine `@fresh` snapshot on every boot
  boot.initrd.systemd = {
    enable = true;
    services.rollback = {
      description = "Rollback Btrfs root (@) subvolume to @fresh";
      wantedBy = [ "initrd.target" ];
      requires = [ "dev-${vgName}-root.device" ];
      after = [
        "systemd-cryptsetup@${luksName}.service"
        "dev-${vgName}-root.device"
      ];
      before = [ "sysroot.mount" ];
      unitConfig.DefaultDependencies = "no";
      serviceConfig.Type = "oneshot";
      script = ''
        mkdir -p /mnt
        mount -t btrfs -o subvolid=5 /dev/${vgName}/root /mnt

        # Delete any nested subvolumes systemd created inside @ (e.g. portables/machines)
        btrfs subvolume list -o /mnt/@ |
          cut -f9- -d' ' |
          while IFS= read -r subvolume; do
            echo "Deleting nested subvolume /$subvolume..."
            btrfs subvolume delete "/mnt/$subvolume"
          done

        echo "Deleting current @ subvolume..."
        btrfs subvolume delete /mnt/@

        echo "Restoring @ from @fresh..."
        btrfs subvolume snapshot /mnt/@fresh /mnt/@

        umount /mnt
      '';
    };
  };

  # Persist essential system state onto @persist (/persist)
  environment.persistence."/persist" = {
    hideMounts = true;

    directories = [
      "/var/lib/nixos" # Preserves deterministic UID/GID allocations
      "/var/lib/systemd" # Preserves timers, backlight, random-seed, and coredumps
      "/var/lib/NetworkManager" # NetworkManager leases & state
      "/etc/NetworkManager/system-connections" # Saved Wi-Fi & Ethernet profiles
      "/var/lib/iwd" # Saved iwd Wi-Fi credentials (since wifi.backend = "iwd")
      "/var/lib/bluetooth" # Paired Bluetooth devices
      "/var/lib/docker" # Docker images, volumes, and containers (from dev.nix)
      "/var/lib/postgresql" # PostgreSQL databases (from dev.nix)
      "/var/lib/cups" # Printer state (from services.printing in plasma.nix)
      "/var/lib/smartmontools" # Preserves smartd self-test schedules & drive state
      "/var/db/sudo" # Sudo lecture & timestamp state
    ];

    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
    ];
  };
}
