# 🐾 Capybara: Modular NixOS Flake for Raspberry Pi 5

This repository contains the modular, pure-Flake NixOS system configuration for **Capybara**, a Raspberry Pi 5 (`aarch64-linux`) desktop and embedded Linux development workstation [0.1.15]. It builds on [nvmd/nixos-raspberrypi](https://github.com "nvmd/nixos-raspberrypi GitHub repository") for native Raspberry Pi 5 hardware support, a 16K page-size kernel, LUKS-on-LVM-on-Btrfs NVMe storage tuning, an impermanent root filesystem (`@` → `@fresh`), automated `btrbk` snapshots, and non-root access to GPIO, SPI, I2C, and UART peripherals [0.1.15].

______________________________________________________________________

## 🏗️ Architecture & Directory Layout

The configuration separates host-specific hardware/storage definitions from reusable system modules and lives in user-space (`~/nixos-config`) so daily edits, formatting (`treefmt-nix`), and Git operations never require `sudo` [0.1.15].

```text
~/nixos-config/
├── flake.lock
├── flake.nix                          # Single-nixpkgs flake entrypoint, treefmt & devShell
├── treefmt.nix                        # Repo-wide formatting & linting (nixfmt, deadnix, statix, mdformat)
├── hosts/
│   └── capybara/
│       ├── default.nix                # Host config (hostname, timezone, ZRAM/swap, btrbk, fstrim, tags)
│       └── hardware-configuration.nix # LUKS, LVM, 16K Btrfs subvolumes, & vfat boot automounts
└── modules/
    ├── common/
    │   ├── impermanence.nix           # Stage-1 systemd rollback (@ -> @fresh) & /persist bindings
    │   ├── network.nix                # NetworkManager (iwd), Bluetooth, hardened OpenSSH, nmap/mtr
    │   ├── nix.nix                    # Flakes, Cachix, nix-ld, nh, Fish/Bash, man/info docs, lsinitrd
    │   ├── security.nix               # Firewall, hardened sysctl, tmpfiles password perms, lynis/vulnix
    │   └── users.nix                  # Declarative user hashes, sudo/polkit, hardware groups, POSIX.4 PAM limits
    ├── desktop/
    │   └── plasma.nix                 # KDE Plasma 6, SDDM (Wayland), PipeWire, mpv, Firefox, Nerd Fonts
    ├── hardware/
    │   └── rpi5.nix                   # config.txt firmware options, 4-stage fan curve, GPIO/SPI/I2C, vcgencmd
    └── profiles/
        └── dev.nix                    # Docker, Wireshark, GPG SSH agent, direnv, editors & C/Python/Rust tools
```

______________________________________________________________________

## 🎨 System vs. User Separation

To maintain strict security boundaries, user-space profiles and personal cryptographic keys are **completely decoupled** from system control \[0.1.15\]:

- **System Layer (`~/nixos-config`)**: Manages bare-metal kernel flags, hardware interfaces, impermanence persistence mappings, firewall/sysctl hardening, services, desktop environments, and global development toolchains [0.1.15].
- **User Layer (`~/.config/home-manager`)**: Managed autonomously in user-space via a standalone Home Manager repository (`hm-switch`), handling Fish/Bash shells, Starship, Kitty (Tokyo Night), Zed, Neovim, Git/Delta, and personal SSH keys [0.1.15].

______________________________________________________________________

## ⚙️ Hardware, Storage & Impermanence

- **16K Page-Size Kernel & Tiered Swap**: Runs the Raspberry Pi 5 16K page-size kernel paired with high-priority `zstd` ZRAM (`priority = 100`, `vm.swappiness = 180`), backed by a 16 GiB NVMe swapfile (`/.swapvol/swapfile`, `priority = 3`) and LVM swap volume (`/dev/vg/swap`, `priority = 2`) [0.1.15].
- **PCIe Gen 3.0 & 16 KiB Btrfs Tuning**: Enables `pciex1_gen = "3"`, `bypassWorkqueues = true` on LUKS (`luksroot`), and 16 KiB sectorsize Btrfs (`compress=zstd:1`, `discard=async`, `commit=60`, `noatime`) across subvolumes `@`, `@fresh`, `@home`, `@nix`, `@persist`, `@log`, `@swap`, and `@snapshot` [0.1.15].
- **Impermanent Root (`@` → `@fresh`) & `btrbk` Snapshots**: A stage-1 systemd service (`rollback.service`) resets `@` to the pristine read-only `@fresh` snapshot on every boot while `impermanence` persists essential `/etc` and `/var/lib` state in `/persist`. `services.btrbk` takes hourly read-only snapshots of `/home` and `/persist` into `/.snapshot` (`24h 7d 4w`), paired with weekly `btrfs scrub` and automount-aware `fstrim`.
- **Raspberry Pi 5 Peripherals & Cooling**: Configures a 4-stage PWM fan curve (50°C–75°C), RTC battery charging (`rtc_bbat_vchg`), hardware watchdog (`RuntimeWatchdogSec = "15s"`), V3D/VC4 Wayland acceleration, `vcgencmd` / `rpi-eeprom-config`, and non-root `0660` device access for RP1 GPIO (`gpiochip0`), SPI (`/dev/spidev0.*`), I2C (`/dev/i2c-1`), and UART [0.1.15].
- **Security Hardening**: Enforces `users.mutableUsers = false` with declarative `yescrypt` hashes in `/persist/passwords`, locked-down SSH (`PermitRootLogin = "no"`, `X11Forwarding = false`, `AllowUsers = [ "etheisen" ]`), `umask=0077` on `/boot` and `/boot/firmware`, restricted Nix daemon access (`@wheel`), hardened `sysctl` flags, and on-demand `lynis` / `vulnix` auditing.

______________________________________________________________________

## 🚀 Rebuilding & Deploying

Because Nix Flakes only evaluate files tracked by Git, format with `nix fmt` and stage newly created files (`git add`) before building [0.1.15]. This repository uses `nh` (`programs.nh.flake = "/home/etheisen/nixos-config"`) for streamlined builds and switches [0.1.15].

### 1. Format and Stage Changes

```fish
cd ~/nixos-config
nix fmt
git add .
```

### 2. Test Build (Optional)

Verify evaluation and check which derivations will download vs. compile without activating \[0.1.15\]:

```fish
nh os build
```

### 3. Activate Configuration

Build and switch to the new generation \[0.1.15\]:

```fish
nh os switch
```

*(A stub `/etc/nixos/flake.nix` redirect and the `capybara` flake registry alias are also configured for standard `nix` or `nixos-rebuild` commands [0.1.15].)*

### 4. Commit and Push to Git

```fish
git commit -m "Describe your configuration changes here"
git push
```

______________________________________________________________________

## 🛡️ Upstream Integrations & Binary Caches

To avoid compiling the custom Raspberry Pi 5 kernel and overlays from source, `flake.nix` inherits `nixpkgs` directly from `nixos-raspberrypi` (`treefmt-nix` follows `nixos-raspberrypi/nixpkgs`, while `impermanence` drops unused transitive inputs) and pulls prebuilt binaries from Cachix \[0.1.15\]:

- **Upstream Framework**: [nvmd/nixos-raspberrypi](https://github.com "nvmd/nixos-raspberrypi GitHub repository") [0.1.15]
- **Impermanence Module**: [nix-community/impermanence](https://github.com "nix-community/impermanence GitHub repository")
- **Cache URL**: [nixos-raspberrypi.cachix.org](https://cachix.org "nixos-raspberrypi Cachix binary cache") [0.1.15]

> **Update Tip:** Before running `nix flake update`, check [status.nixos.org](https://nixos.org "NixOS infrastructure status") or test with `nh os build -- --dry-run` (`git checkout flake.lock` to revert if needed) to verify that heavy `aarch64-linux` desktop packages like KDE Plasma or LibreOffice are already cached by Hydra [0.1.15].
