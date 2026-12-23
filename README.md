# 🐾 Capybara: A Modular NixOS Flake for Raspberry Pi 5

This repository contains the modular, pure-Flake NixOS system configuration for **Capybara**, a Raspberry Pi 5 (`aarch64-linux`) desktop and embedded Linux development workstation. It builds on [nvmd/nixos-raspberrypi](https://github.com) for native Raspberry Pi 5 hardware support, a 16K page-size kernel, LUKS-on-LVM-on-Btrfs NVMe storage tuning, an impermanent root filesystem (`@` → `@fresh`), automated `btrbk` snapshots, and non-root access to GPIO, SPI, I2C, and UART peripherals.

______________________________________________________________________

## 🏗️ Architecture & Directory Layout

The configuration separates host-specific hardware/storage definitions from reusable system modules and lives in user-space (`~/Projects/nixos/nixos-config`) so daily edits, formatting (`treefmt-nix`), and Git operations never require `sudo`. Host-level parameters (`username`, `fullName`, `users`, `sshUsers`, `flakeDir`, `timeZone`, `luksUuid`, and `swapDevice`) are centralized in a `hostSpec` structure inside `flake.nix` and passed through `mkRpiHost` to every module.

```textA
~/Projects/nixos/nixos-config/
├── flake.lock
├── flake.nix                          # Single-nixpkgs flake entrypoint, mkRpiHost, hostSpec & devShell
├── treefmt.nix                        # Ordered repo-wide formatting & linting (deadnix -> statix -> nixfmt, mdformat)
├── hosts/
│   └── capybara/
│       ├── default.nix                # Host config (timezone, registry, ZRAM/LVM swap, btrbk, fstrim, tags)
│       └── hardware-configuration.nix # LUKS, LVM, 16K Btrfs subvolumes, & 5m-timeout vfat boot automounts
└── modules/
    ├── common/
    │   ├── impermanence.nix           # Stage-1 systemd rollback (@ -> @fresh) & /persist bindings
    │   ├── network.nix                # NetworkManager (iwd), Bluetooth, auto-wired OpenSSH AllowUsers, nmap/mtr
    │   ├── nix.nix                    # Flakes, Cachix, nix-ld, nh, /etc/nixos stub, Fish/Bash, docs, lsinitrd
    │   ├── security.nix               # Firewall, hardened sysctl, tmpfiles password perms, lynis/vulnix
    │   └── users.nix                  # Immutable users, mkUser helper, sudo/polkit, hardware groups, POSIX.4 PAM limits
    ├── desktop/
    │   └── plasma.nix                 # KDE Plasma 6, SDDM (Wayland), PipeWire, mpv, Firefox, Nerd Fonts
    ├── hardware/
    │   └── rpi5.nix                   # config.txt firmware options, 4-stage fan curve, GPIO/SPI/I2C, vcgencmd
    └── profiles/
        └── dev.nix                    # Docker, PostgreSQL (auto-wired), Wireshark, GPG SSH agent, direnv & C/Python/Rust tools
```

______________________________________________________________________

## 🎨 System vs. User Separation

To maintain strict security boundaries, user-space profiles and personal cryptographic keys are **completely decoupled** from system control:

- **System Layer (`~/Projects/nixos/nixos-config`)**: Manages bare-metal kernel flags, hardware interfaces, impermanence persistence mappings, firewall/sysctl hardening, services, desktop environments, and global development toolchains.
- **User Layer (`~/.config/home-manager`)**: Managed autonomously in user-space via a standalone Home Manager repository (`hm-switch`), handling Fish/Bash shells, Starship, Kitty (Tokyo Night), Zed, Neovim, Git/Delta, and personal SSH keys.

______________________________________________________________________

## ⚙️ Hardware, Storage & Impermanence

- **16K Page-Size Kernel & Tiered Swap**: Runs the Raspberry Pi 5 16K page-size kernel paired with high-priority `zstd` ZRAM (`priority = 100`, `vm.swappiness = 180`), backed directly by an LVM swap logical volume (`/dev/vg/swap`, `priority = 10`) without Btrfs CoW overhead.
- **PCIe Gen 3.0 & 16 KiB Btrfs Tuning**: Enables `pciex1_gen = "3"`, `bypassWorkqueues = true` on LUKS (`luksroot`), and 16 KiB sectorsize Btrfs (`compress=zstd:1`, `discard=async`, `commit=60`, `noatime`) across active subvolumes `@`, `@fresh`, `@home`, `@nix`, `@persist` (`neededForBoot = true`), `@log` (`neededForBoot = true`), and `@snapshot`.
- **Impermanent Root (`@` → `@fresh`) & `btrbk` Snapshots**: A stage-1 systemd service (`rollback.service`) safely removes any nested subvolumes and resets `@` to the pristine read-only `@fresh` snapshot on every boot while `impermanence` persists essential `/etc` and `/var/lib` state in `/persist`. `services.btrbk` takes hourly read-only snapshots of `/home` and `/persist` into `/.snapshot` (`24h 7d 4w`), paired with weekly `btrfs scrub` and automount-aware `fstrim` (with a `5min` idle timeout on `/boot` and `/boot/firmware`).
- **Raspberry Pi 5 Peripherals & Cooling**: Configures a 4-stage PWM fan curve (50°C–75°C), RTC battery charging (`rtc_bbat_vchg`), hardware watchdog (`RuntimeWatchdogSec = "15s"`), V3D/VC4 Wayland acceleration, `vcgencmd` / `rpi-eeprom-config`, and non-root `0660` device access for RP1 GPIO (`gpiochip0`), SPI (`/dev/spidev0.*`), I2C (`/dev/i2c-1`), and UART.
- **Multi-User & Service Automation**: Uses `users.mutableUsers = false` with `yescrypt` hashes in `/persist/passwords`, a `mkUser` helper (`bash` default shell, `fish` for `etheisen`), auto-wired SSH `AllowUsers` (from `hostSpec.sshUsers` and declarative `authorizedKeys`), and auto-provisioned PostgreSQL databases and roles for `hostSpec.users`.
- **Security Hardening**: Enforces locked-down SSH (`PermitRootLogin = "no"`, `X11Forwarding = false`), `umask=0077` on `/boot` and `/boot/firmware`, restricted Nix daemon access (`@wheel`, `max-jobs = 1`, `cores = 4`), hardened `sysctl` flags, and on-demand `lynis` / `vulnix` auditing.

______________________________________________________________________

## 🚀 Rebuilding & Deploying

Because Nix Flakes only evaluate files tracked by Git, format with `nix fmt` and stage newly created files (`git add`) before building. This repository uses `nh` (`programs.nh.flake = "/home/etheisen/Projects/nixos/nixos-config"`) for streamlined builds and switches.

### 1. Format and Stage Changes

```fish
cd ~/Projects/nixos/nixos-config
nix fmt
git add .
```

### 2. Test Build (Optional)

Verify evaluation and check which derivations will download vs. compile without activating:

```fish
nh os build
```

### 3. Activate Configuration

Build and switch to the new generation:

```fish
nh os switch
```

_(A declaratively generated `/etc/nixos/flake.nix` stub and the `capybara` flake registry alias automatically forward standard `nix` or `nixos-rebuild` commands to `~/Projects/nixos/nixos-config`.)_

### 4. Commit and Push to Git

```fish
git commit -m "Describe your configuration changes here"
git push
```

______________________________________________________________________

## 🛡️ Upstream Integrations & Binary Caches

To avoid compiling the custom Raspberry Pi 5 kernel and overlays from source, `flake.nix` inherits `nixpkgs` directly from `nixos-raspberrypi` (`treefmt-nix` follows `nixos-raspberrypi/nixpkgs`, while `impermanence` drops unused transitive inputs) and pulls prebuilt binaries from Cachix:

- **Upstream Framework**: [nvmd/nixos-raspberrypi](https://github.com)
- **Impermanence Module**: [nix-community/impermanence](https://github.com)
- **Cache URL**: [nixos-raspberrypi.cachix.org](https://cachix.org)

> **Update Tip:** Before running `nix flake update`, check [status.nixos.org](https://nixos.org) or test with `nh os build -- --dry-run` (`git checkout flake.lock` to revert if needed) to verify that heavy `aarch64-linux` desktop packages like KDE Plasma or LibreOffice are already cached by Hydra.

# 🐾 Capybara: Modular NixOS Flake for Raspberry Pi & UEFI Systems

This repository contains the modular, pure-Flake NixOS system configuration for **Capybara**, a Raspberry Pi 5 (`aarch64-linux`) desktop and embedded Linux development workstation, structured for turnkey deployment across both Raspberry Pi boards and standard UEFI systems. It builds on [nvmd/nixos-raspberrypi](https://github.com) and [nix-community/disko](https://github.com) for native Raspberry Pi 5 hardware support, a 16K page-size kernel, declarative LUKS-on-LVM-on-Btrfs NVMe partitioning, an impermanent root filesystem (`@` → `@fresh`), automated `btrbk` snapshots, and non-root access to GPIO, SPI, I2C, and UART peripherals.

______________________________________________________________________

## 🏗️ Architecture & Directory Layout

The configuration separates host-specific hardware definitions from reusable system modules and lives in user-space (`~/Projects/nixos/nixos-config`) so daily edits, formatting (`treefmt-nix`), and Git operations never require `sudo`. Host-level parameters (`hostName`, `isRaspberryPi`, `hasFirmwarePartition`, `username`, `fullName`, `users`, `sshUsers`, `flakeDir`, `timeZone`, `diskDevice`, `luksUuid`, `swapSize`, and `pageSize`) are centralized in a `hostSpec` structure inside `flake.nix` and passed through `mkHost` to every module.

```text
~/Projects/nixos/nixos-config/
├── flake.lock
├── flake.nix                          # Unified flake entrypoint (mkHost, hostSpec, disko, devShell)
├── treefmt.nix                        # Ordered repo-wide formatting & linting (deadnix -> statix -> nixfmt, shfmt, mdformat)
├── scripts/
│   └── deploy.sh                      # Turnkey nixos-anywhere bootstrapper (LUKS key, yescrypt hashes, repo copy)
├── hosts/
│   └── capybara/
│       ├── default.nix                # Host config (timezone, registry, ZRAM, btrbk, fstrim, kernel tags)
│       └── hardware-configuration.nix # Initrd kernel modules & hostPlatform
└── modules/
    ├── common/
    │   ├── impermanence.nix           # Stage-1 systemd rollback (@ -> @fresh) & /persist bindings
    │   ├── network.nix                # NetworkManager (iwd), Bluetooth, auto-wired OpenSSH AllowUsers, nmap/mtr
    │   ├── nix.nix                    # Flakes, Cachix, nix-ld, nh, /etc/nixos stub, Fish/Bash, docs, lsinitrd
    │   ├── security.nix               # Firewall, hardened sysctl, tmpfiles password perms, lynis/vulnix
    │   └── users.nix                  # Immutable users, mkUser helper, sudo/polkit, hardware groups, POSIX.4 PAM limits
    ├── desktop/
    │   └── plasma.nix                 # KDE Plasma 6, SDDM (Wayland), PipeWire, mpv, Firefox, Nerd Fonts
    ├── hardware/
    │   ├── btrfs-luks-disko.nix       # Declarative GPT/LUKS/LVM/Btrfs layout (4K default, 16K RPi5 override, @fresh)
    │   └── rpi5.nix                   # config.txt firmware options, 4-stage fan curve, GPIO/SPI/I2C, vcgencmd
    └── profiles/
        └── dev.nix                    # Docker, PostgreSQL (auto-wired), Wireshark, GPG SSH agent, direnv & C/Python/Rust tools
```

______________________________________________________________________

## 🎨 System vs. User Separation

To maintain strict security boundaries and multi-user flexibility, user-space profiles and personal preferences are **completely decoupled** from system control:

- **System Layer (`~/Projects/nixos/nixos-config`)**: Manages bare-metal kernel flags, declarative `disko` storage layouts, hardware interfaces, impermanence persistence mappings, firewall/sysctl hardening, system services, desktop environments, and global development toolchains.
- **User Layer (`~/.config/home-manager`)**: Managed autonomously in user-space via a standalone multi-architecture Home Manager repository (`hm-switch`), handling Fish/Bash shells, Starship, Kitty (Tokyo Night), Zed, Neovim, Git/Delta, per-user keyboard options (`ctrl:swapcaps`), and personal SSH keys.

______________________________________________________________________

## ⚙️ Hardware, Storage & Impermanence

- **16K Page-Size Kernel & Tiered Swap**: Runs the Raspberry Pi 5 16K page-size kernel paired with high-priority `zstd` ZRAM (`priority = 100`, `vm.swappiness = 180`), backed directly by a `disko`-managed LVM swap logical volume (`/dev/vg/swap`, `16G`, `priority = 10`, `--pagesize 16384`) without Btrfs CoW overhead.
- **Declarative 4K / 16K `disko` Storage (`btrfs-luks-disko.nix`)**: Partitions GPT storage (`FIRMWARE` `1G` `hidden, msftdata` when `hasFirmwarePartition = true`, `ESP` `1G` `boot, legacy_boot, esp`, and `system` `8E00` LUKS `luksroot` with `bypassWorkqueues = true`), formatting Btrfs (`compress=zstd:1`, `discard=async`, `commit=60`, `noatime`) with a configurable `pageSize` (`4096` default, `16384` for Raspberry Pi 5) across `@`, `@fresh`, `@home`, `@nix`, `@persist` (`neededForBoot = true`), `@log` (`neededForBoot = true`), and `@snapshot`.
- **Impermanent Root (`@` → `@fresh`) & `btrbk` Snapshots**: A stage-1 systemd service (`rollback.service`) safely removes any nested subvolumes and resets `@` to the pristine read-only `@fresh` snapshot on every boot while `impermanence` persists essential `/etc` and `/var/lib` state in `/persist`. `services.btrbk` takes hourly read-only snapshots of `/home` and `/persist` into `/.snapshot` (`24h 7d 4w`), paired with weekly `btrfs scrub` and automount-aware `fstrim` (with a `5min` idle timeout on `/boot` and `/boot/firmware`).
- **Raspberry Pi 5 Peripherals & Cooling**: Configures a 4-stage PWM fan curve (50°C–75°C), RTC battery charging (`rtc_bbat_vchg`), hardware watchdog (`RuntimeWatchdogSec = "15s"`), V3D/VC4 Wayland acceleration, `vcgencmd` / `rpi-eeprom-config`, and non-root `0660` device access for RP1 GPIO (`gpiochip0`), SPI (`/dev/spidev0.*`), I2C (`/dev/i2c-1`), and UART.
- **Multi-User & Service Automation**: Uses `users.mutableUsers = false` with `yescrypt` hashes in `/persist/passwords`, a `mkUser` helper (`bash` default shell, `fish` for `etheisen`), auto-wired SSH `AllowUsers` (from `hostSpec.sshUsers` and declarative `authorizedKeys`), and auto-provisioned PostgreSQL databases and roles for `hostSpec.users`.
- **Security Hardening**: Enforces locked-down SSH (`PermitRootLogin = "no"`, `X11Forwarding = false`), `umask=0077` on `/boot` and `/boot/firmware`, restricted Nix daemon access (`@wheel`, `max-jobs = 1`, `cores = 4`), hardened `sysctl` flags, and on-demand `lynis` / `vulnix` auditing.

______________________________________________________________________

## 🚀 Rebuilding & Deploying

### Routine Updates (`nh os switch`)

Because Nix Flakes only evaluate files tracked by Git, format with `nix fmt` and stage newly created files (`git add`) before building. This repository uses `nh` (`programs.nh.flake = "/home/etheisen/Projects/nixos/nixos-config"`) for streamlined builds and switches:

```fish
cd ~/Projects/nixos/nixos-config
nix fmt
git add .
nh os build    # Optional dry-run / build check
nh os switch   # Activate new generation
```

_(A declaratively generated `/etc/nixos/flake.nix` stub and the `${hostSpec.hostName}` flake registry alias automatically forward standard `nix` or `nixos-rebuild` commands to `~/Projects/nixos/nixos-config`.)_

### Turnkey Bare-Metal Deployment (`scripts/deploy.sh`)

To provision a blank drive on a target machine booted into a NixOS installer ISO, run `scripts/deploy.sh` from a control host (or enter `nix develop` for `disko` and `nixos-anywhere`). The script prompts for the LUKS passphrase, `root` password, and user password, stages `/persist/passwords` and a clean Git archive of `nixos-config` in `/home/<user>/Projects/nixos/nixos-config`, partitions the disk via `disko`, creates `@fresh`, and installs NixOS:

```fish
./scripts/deploy.sh capybara nixos@<target-ip> etheisen
```

### Commit and Push to Git

```fish
git commit -m "Describe your configuration changes here"
git push
```

______________________________________________________________________

## 🛡️ Upstream Integrations & Binary Caches

To avoid compiling the custom Raspberry Pi 5 kernel and overlays from source, `mkHost` in `flake.nix` uses `nixos-raspberrypi.inputs.nixpkgs` for Raspberry Pi hosts (`isRaspberryPi = true`) while using top-level `nixpkgs` (`nixos-26.05`) for standard UEFI hosts (`isRaspberryPi = false`):

- **Upstream Framework**: [nvmd/nixos-raspberrypi](https://github.com)
- **Declarative Partitioning**: [nix-community/disko](https://github.com)
- **Impermanence Module**: [nix-community/impermanence](https://github.com)
- **Cache URL**: [nixos-raspberrypi.cachix.org](https://cachix.org)

> **Update Tip:** Before running `nix flake update`, check [status.nixos.org](https://nixos.org) or test with `nh os build -- --dry-run` (`git checkout flake.lock` to revert if needed) to verify that heavy `aarch64-linux` desktop packages like KDE Plasma or LibreOffice are already cached by Hydra.
