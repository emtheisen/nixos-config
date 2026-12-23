{
  lib,
  disko,
  hostSpec,
  ...
}:

let
  pageSize = toString (hostSpec.pageSize or 4096);
  hasFirmware = hostSpec.hasFirmwarePartition or true;
  safeHost = builtins.replaceStrings [ "-" ] [ "_" ] hostSpec.hostName;
  luksName = hostSpec.luksName or "luks_${safeHost}";
  vgName = hostSpec.vgName or "vg_${safeHost}";
  partSuffix = if hostSpec.hostName == "capybara" then "" else "-${hostSpec.hostName}";

  btrfsCommonOpts = [
    "compress=zstd:1"
    "discard=async"
    "commit=60"
    "noatime"
  ];
  vfatBootOpts = [
    "noatime"
    "noauto"
    "x-systemd.automount"
    "x-systemd.idle-timeout=5min"
    "umask=0077"
  ];
in
{
  imports = [
    disko.nixosModules.disko
  ];

  # Standard UEFI bootloader for non-Raspberry Pi hosts
  boot.loader = lib.mkIf (!hasFirmware) {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  boot.initrd.luks.devices.${luksName} = {
    # Pin by UUID if specified in hostSpec (for pre-existing installs)
    device = lib.mkIf (hostSpec ? luksUuid) (lib.mkForce "/dev/disk/by-uuid/${hostSpec.luksUuid}");
    allowDiscards = true;
    bypassWorkqueues = true;
  };

  disko.devices = {
    disk.main = {
      type = "disk";
      device = hostSpec.diskDevice;
      content = {
        type = "gpt";
        partitions =
          (lib.optionalAttrs hasFirmware {
            FIRMWARE = {
              label = "FIRMWARE${partSuffix}";
              size = "1G";
              type = "0700"; # msftdata
              attributes = [ 62 ]; # hidden
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot/firmware";
                mountOptions = vfatBootOpts;
                extraArgs = [
                  "-n"
                  "BOOT"
                ];
              };
            };
          })
          // {
            ESP = {
              label = "ESP${partSuffix}";
              size = "1G";
              type = "EF00"; # boot, esp
              attributes = lib.optionals hasFirmware [ 2 ]; # legacy_boot on RPi
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = vfatBootOpts;
                extraArgs = [
                  "-n"
                  "EFI"
                ];
              };
            };
            "system${partSuffix}" = {
              size = "100%";
              type = "8E00"; # lvm
              content = {
                type = "luks";
                name = luksName;
                passwordFile = "/tmp/secret.key";
                extraFormatArgs = [
                  "--label"
                  "CRYPT"
                ];
                settings = {
                  allowDiscards = true;
                  bypassWorkqueues = true;
                };
                content = {
                  type = "lvm_pv";
                  vg = vgName;
                };
              };
            };
          };
      };
    };

    lvm_vg.${vgName} = {
      type = "lvm_vg";
      lvs = {
        swap = {
          size = hostSpec.swapSize;
          content = {
            type = "swap";
            discardPolicy = "both";
            priority = 10;
            extraArgs = [
              "-L"
              "swap"
              "--pagesize"
              pageSize
            ];
          };
        };
        root = {
          size = "100%FREE";
          content = {
            type = "btrfs";
            extraArgs = [
              "-f"
              "-L"
              "nixos"
              "--sectorsize"
              pageSize
            ];
            postCreateHook = ''
              MNT=$(mktemp -d)
              mount -t btrfs /dev/${vgName}/root "$MNT"
              btrfs subvolume snapshot -r "$MNT/@" "$MNT/@fresh"
              umount "$MNT"
              rmdir "$MNT"
            '';
            subvolumes = {
              "@" = {
                mountpoint = "/";
                mountOptions = btrfsCommonOpts;
              };
              "@home" = {
                mountpoint = "/home";
                mountOptions = btrfsCommonOpts;
              };
              "@nix" = {
                mountpoint = "/nix";
                mountOptions = btrfsCommonOpts;
              };
              "@persist" = {
                mountpoint = "/persist";
                mountOptions = btrfsCommonOpts;
              };
              "@log" = {
                mountpoint = "/var/log";
                mountOptions = btrfsCommonOpts;
              };
              "@snapshot" = {
                mountpoint = "/.snapshot";
                mountOptions = btrfsCommonOpts;
              };
            };
          };
        };
      };
    };
  };

  fileSystems."/boot".device = lib.mkIf (hostSpec ? espUuid) (
    lib.mkForce "/dev/disk/by-uuid/${hostSpec.espUuid}"
  );
  fileSystems."/boot/firmware".device = lib.mkIf (hostSpec ? firmwareUuid) (
    lib.mkForce "/dev/disk/by-uuid/${hostSpec.firmwareUuid}"
  );
  fileSystems."/persist".neededForBoot = true;
  fileSystems."/var/log".neededForBoot = true;
}
