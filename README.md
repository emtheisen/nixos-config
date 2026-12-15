# 🐾 Capybara: Modular NixOS Flake for Raspberry Pi 5

This repository contains the modularized, pure-Flake system configuration for **Capybara**, a multi-user Raspberry Pi 5 (`aarch64-linux`) development environment. It utilizes the optimized upstream community flake `nvmd/nixos-raspberrypi` to deliver native hardware support, customized cooling profiles, and NVMe-tiering performance enhancements.

---

## 🏗️ Architecture & Directory Layout

The configuration is strictly broken up using a modular infrastructure to isolate core hardware definitions from operating system policies, enabling clean scalability.

```text
/etc/nixos/
├── flake.lock
├── flake.nix                  # Unified system input entrypoint & binary caches
├── hosts/
│   └── capybara/
│       ├── default.nix        # Host-specific wrapper (hostname, timezone, tags)
│       ├── hardware-configuration.nix # Disks, filesystems, and device IDs
│       └── pi5-configtxt.nix  # Custom config.txt parameters (Fan temps, PCIe Gen3)
└── modules/
    ├── core.nix               # Main system profile (Plasma 6, Pipewire, Apps)
    ├── network-config.nix     # Optional alternative systemd-networkd layout
    └── users-stub.nix         # Installation profiles & passwordless administrative fallback
```

---

## 🎨 System vs. User Separation

To maintain strict security barriers, user-space profiles and personal cryptographic keys are **completely decoupled** from root control:
* **System Layer (`/etc/nixos`)**: Manages the bare-metal kernel flags, services, desktop environments, Docker integration, and global application matrices.
* **User Layer (`~/.config/home-manager`)**: Managed autonomously in user-space via a standalone Home Manager repository. Personal SSH deployment keys and specific shell attributes (`.ssh/authorized_keys`) live exclusively in user territory and never require `sudo` to alter.

---

## ⚙️ Pi 5 Hardware Enhancements Included

* **Custom Fan Curve**: Fine-tuned cooling steps inside `pi5-configtxt.nix` targeting structural fan speed modulations between 50°C and 75°C to avoid throttling.
* **PCIe Gen 3.0**: Enabled high-speed `pciex1` paths explicitly to exploit maximal read/write performance from connected NVMe drives.
* **ZRAM & NVMe Swap Tiering**: High-priority `zstd` compressed memory swap handles standard spikes, backed by a lower-priority 16 GiB NVMe swapfile partition for heavy compilation tasks.
* **Hardware Graphics Acceleration**: Native mapping for V3D GPU acceleration paired with mpv-hardware pipelines on Wayland profiles.

---

## 🚀 Rebuilding & Deploying

Because Nix Flakes strictly analyze items tracked within the repository state, any newly modified configurations **must be staged and committed in Git** prior to evaluation.

### 1. Stage and Commit Your Changes
```bash
cd /etc/nixos
sudo git add .
sudo git commit -m "Describe your configuration changes here"
```

### 2. Perform a Test Evaluation (Dry Build)
To verify your syntax resolves cleanly without executing real changes:
```bash
sudo nixos-rebuild dry-build --flake .#capybara
```

### 3. Deploy and Apply Globally
To compile your modifications and activate them on the machine:
```bash
sudo -E nixos-rebuild switch --flake .#capybara
```
*(Note: The `-E` flag is critical if you are syncing with remote platforms; it forwards your user `SSH_AUTH_SOCK` context up through root namespaces to preserve your GitHub keys.)*

---

## 🛡️ Upstream Integrations & Binary Caches

This setup utilizes the community cache optimization targets to bypass long, local source compilation processes for custom aarch64 kernels:
* **Cache URL**: `https://nixos-raspberrypi.cachix.org`
* **Upstream Framework**: [nvmd/nixos-raspberrypi](https://github.com)

