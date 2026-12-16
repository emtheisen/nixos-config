# 🐾 Capybara: Modular NixOS Flake for Raspberry Pi 5

This repository contains the modular, pure-Flake NixOS system configuration for Capybara, a Raspberry Pi 5 (aarch64-linux) desktop and development workstation. It builds on [nvmd/nixos-raspberrypi](https://github.com/nvmd/nixos-raspberrypi) for native Raspberry Pi 5 hardware support, a 16K page-size kernel, LUKS-on-LVM-on-Btrfs NVMe storage tuning, and customized active cooling profiles.

______________________________________________________________________

## 🏗️ Architecture & Directory Layout

The configuration separates host-specific hardware/storage definitions from reusable system modules and lives in user-space
(e.g. `~/nixos-config`) so daily edits and Git operations never require `sudo`.

```text
~/nixos-config/
├── flake.lock
├── flake.nix                      # Single-nixpkgs flake entrypoint & devShell (nom)
├── hosts/
│   └── capybara/
│       ├── default.nix            # Host configuration (hostname, timezone, ZRAM/swap, tags)
│       └── hardware-configuration.nix # LUKS, LVM, Btrfs subvolumes, and NVMe mount options
└── modules/
    ├── common/
    │   ├── network.nix            # NetworkManager (iwd), Bluetooth, hardened OpenSSH, uucp
    │   ├── nix.nix                # Flakes, Cachix substituter, nix-ld, nh, storage tools
    │   └── users.nix              # User accounts, sudo/polkit policies, group memberships
    ├── desktop/
    │   └── plasma.nix             # KDE Plasma 6, SDDM (Wayland), PipeWire, mpv, GUI apps
    ├── hardware/
    │   └── rpi5.nix               # config.txt firmware options, 4-stage fan curve, PCIe Gen 3
    └── profiles/
        └── dev.nix                # Docker, Wireshark, GnuPG SSH agent, editors & toolchains
```

______________________________________________________________________

## 🎨 System vs. User Separation

To maintain strict security barriers, user-space profiles and personal cryptographic keys are **completely decoupled** from system control:

- **System Layer (`~/nixos-config`)**: Manages the bare-metal kernel flags, services, desktop environments, Docker integration, and global application matrices.

- **User Layer (`~/.config/home-manager`)**: Managed autonomously in user-space via a standalone Home Manager repository. Personal SSH deployment keys and specific shell attributes (`.ssh/authorized_keys`) live exclusively in user territory and never require `sudo` to alter.

______________________________________________________________________

## ⚙️ Hardware & Storage Enhancements

- **16K Page-Size Kernel & Tiered Swap**: Uses the Raspberry Pi 5 16K page-size kernel paired with high-priority zstd ZRAM (priority = 100, vm.swappiness = 180), backed by a 16 GiB NVMe swapfile (/.swapvol/swapfile, priority = 3) and LVM swap volume (/dev/vg/swap, priority = 2).

- **PCIe Gen 3.0 & NVMe Tuning**: Enables pciex1_gen = "3", bypassWorkqueues = true on LUKS (luksroot), compress=zstd:1, discard=async, commit=60, and noatime across Btrfs subvolumes (@, @home, @nix, @persist, @log, @swap, @snapshot).

- **V3D/VC4 Hardware Acceleration**: Hardware-accelerated graphics and Wayland video playback (vo=gpu-next, hwdec=auto-safe in mpv and VA-API/WebRender in Firefox).

- **4-Stage Custom Fan Curve**: Configured in modules/hardware/rpi5.nix via hardware.raspberry-pi.config to ramp PWM fan speeds smoothly between 50°C and 75°C, alongside UART debugging and RTC battery charging (rtc_bbat_vchg).

______________________________________________________________________

## 🚀 Rebuilding & Deploying

Because Nix Flakes only evaluate files tracked by Git, any newly created files must be staged (git add) before building. This repository uses nh (programs.nh.flake = "/home/etheisen/nixos-config") for streamlined builds and switches.

### 1. Stage and Commit Your Changes

```bash
cd ~/nixos-config
git add .
```

### 2. Test Build (Optional)

Verify evaluation and check which derivations will download vs. compile without activating:

```bash
nh os build
```

### 3. Activate Configuration

Build and switch to the new generation:

```bash
nh os switch
```

(A stub /etc/nixos/flake.nix redirect and the capybara flake registry alias are also configured if you run standard nix or nixos-rebuild commands.)

### 4. Commit to Git

```bash
git commit -m "Describe your configuration changes here"
```

______________________________________________________________________

## 🛡️ Upstream Integrations & Binary Caches

To avoid compiling the custom Raspberry Pi 5 kernel and overlays from source, flake.nix inherits nixpkgs directly from nixos-raspberrypi and pulls prebuilt binaries from Cachix:

**Upstream Framework**: [nvmd/nixos-raspberrypi](https://github.com/nvmd/nixos-raspberrypi)

**Cache URL**: [nixos-raspberrypi.cachix.org](https://nixos-raspberrypi.cachix.org)

Update Tip: Before running nix flake update, check status.nixos.org or test with --dry-run (git checkout flake.lock to revert if needed) so heavy aarch64-linux desktop packages like KDE Plasma or LibreOffice are already cached by Hydra.
