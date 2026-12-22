{
  lib,
  modulesPath,
  hostSpec,
  ...
}:

let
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
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "uas"
    "usbhid"
    "sd_mod"
    "usb_storage"
  ];
  boot.initrd.kernelModules = [ "dm-snapshot" ];
  boot.kernelModules = [ ];
  boot.extraModulePackages = [ ];

  boot.initrd.luks.devices = {
    luksroot = {
      device = "/dev/disk/by-uuid/${hostSpec.luksUuid}";
      preLVM = true;
      allowDiscards = true;
      bypassWorkqueues = true;
    };
  };

  fileSystems."/" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@" ] ++ btrfsCommonOpts;
  };

  fileSystems."/home" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@home" ] ++ btrfsCommonOpts;
  };

  fileSystems."/nix" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@nix" ] ++ btrfsCommonOpts;
  };

  fileSystems."/persist" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@persist" ] ++ btrfsCommonOpts;
    neededForBoot = true;
  };

  fileSystems."/var/log" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@log" ] ++ btrfsCommonOpts;
    neededForBoot = true;
  };

  fileSystems."/.snapshot" = {
    device = "/dev/vg/root";
    fsType = "btrfs";
    options = [ "subvol=@snapshot" ] ++ btrfsCommonOpts;
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/EFI";
    fsType = "vfat";
    options = vfatBootOpts;
  };

  fileSystems."/boot/firmware" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    options = vfatBootOpts;
  };

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
