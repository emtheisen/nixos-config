#!/usr/bin/env bash
set -euo pipefail

HOST="${1:-capybara-usb}"
SAFE_HOST="${HOST//-/_}"
LUKS_NAME="luks_${SAFE_HOST}"
VG_NAME="vg_${SAFE_HOST}"
PART_LUKS="/dev/disk/by-partlabel/disk-main-system-${HOST}"
PART_ESP="/dev/disk/by-partlabel/ESP-${HOST}"
PART_FW="/dev/disk/by-partlabel/FIRMWARE-${HOST}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLAKE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
HM_DIR="${HOME}/.config/home-manager"
TARGET_USER="${USER}"

MNT_USB="/mnt/usb"
MNT_BTRFS="/mnt/btrfs-usb"

cleanup() {
	set +e
	if mountpoint -q "${MNT_BTRFS}"; then
		sudo umount "${MNT_BTRFS}"
	fi
	sudo rmdir "${MNT_BTRFS}" 2>/dev/null || true

	if mountpoint -q "${MNT_USB}"; then
		sudo umount -R "${MNT_USB}"
	fi
	sudo rmdir "${MNT_USB}" 2>/dev/null || true

	if [ -d "/dev/${VG_NAME}" ]; then
		sudo vgchange -an "${VG_NAME}" >/dev/null
	fi
	if [ -e "/dev/mapper/${LUKS_NAME}" ]; then
		sudo cryptsetup close "${LUKS_NAME}"
	fi
}
trap cleanup EXIT

for part in "${PART_LUKS}" "${PART_ESP}" "${PART_FW}"; do
	if [ ! -e "${part}" ]; then
		echo "Error: ${part} not found. Is the ${HOST} USB drive attached?" >&2
		exit 1
	fi
done

sudo -v

echo "==> Unlocking ${PART_LUKS}..."
sudo cryptsetup open "${PART_LUKS}" "${LUKS_NAME}"
sudo vgchange -ay "${VG_NAME}"

echo "==> Mounting subvolumes and boot partitions at ${MNT_USB}..."
sudo mkdir -p "${MNT_USB}"
sudo mount -o subvol=@,compress=zstd:1,noatime "/dev/${VG_NAME}/root" "${MNT_USB}"
sudo mkdir -p "${MNT_USB}"/{home,nix,persist,var/log,boot}
sudo mount -o subvol=@home,compress=zstd:1,noatime "/dev/${VG_NAME}/root" "${MNT_USB}/home"
sudo mount -o subvol=@nix,compress=zstd:1,noatime "/dev/${VG_NAME}/root" "${MNT_USB}/nix"
sudo mount -o subvol=@persist,compress=zstd:1,noatime "/dev/${VG_NAME}/root" "${MNT_USB}/persist"
sudo mount -o subvol=@log,compress=zstd:1,noatime "/dev/${VG_NAME}/root" "${MNT_USB}/var/log"

sudo mount "${PART_ESP}" "${MNT_USB}/boot"
sudo mkdir -p "${MNT_USB}/boot/firmware"
sudo mount "${PART_FW}" "${MNT_USB}/boot/firmware"

echo "==> Syncing /persist state..."
sudo mkdir -p "${MNT_USB}/persist"/{home-manager,wolfram,passwords,etc/NetworkManager/system-connections,var/lib/iwd,var/lib/bluetooth,var/lib/cups}
sudo rsync -aHAX --delete /persist/home-manager/ "${MNT_USB}/persist/home-manager/"
sudo rsync -aHAX --delete /persist/wolfram/ "${MNT_USB}/persist/wolfram/"
sudo rsync -aHAX /persist/passwords/ "${MNT_USB}/persist/passwords/"
sudo chmod 0700 "${MNT_USB}/persist/passwords"
sudo find "${MNT_USB}/persist/passwords" -maxdepth 1 -type f -exec chmod 0600 {} +

sudo rsync -aHAX /persist/etc/NetworkManager/system-connections/ "${MNT_USB}/persist/etc/NetworkManager/system-connections/"
sudo rsync -aHAX /persist/var/lib/iwd/ "${MNT_USB}/persist/var/lib/iwd/"
sudo rsync -aHAX /persist/var/lib/bluetooth/ "${MNT_USB}/persist/var/lib/bluetooth/"
sudo rsync -aHAX /persist/var/lib/cups/ "${MNT_USB}/persist/var/lib/cups/"

echo "==> Syncing nixos-config and home-manager repositories..."
sudo mkdir -p "${MNT_USB}/home/${TARGET_USER}/Projects/nixos" "${MNT_USB}/home/${TARGET_USER}/.config"
sudo rsync -aHAX --delete "${FLAKE_DIR}/" "${MNT_USB}/home/${TARGET_USER}/Projects/nixos/nixos-config/"
if [ -d "${HM_DIR}" ]; then
	sudo rsync -aHAX --delete "${HM_DIR}/" "${MNT_USB}/home/${TARGET_USER}/.config/home-manager/"
fi
sudo chown -R "${TARGET_USER}:users" "${MNT_USB}/home/${TARGET_USER}/Projects" "${MNT_USB}/home/${TARGET_USER}/.config"

echo "==> Installing NixOS system closure and bootloader for #${HOST}..."
sudo env NIXOS_INSTALL_BOOTLOADER=1 nixos-install \
	--root "${MNT_USB}" \
	--flake "${FLAKE_DIR}#${HOST}" \
	--no-root-password \
	--option accept-flake-config true

echo "==> Resetting @ and @fresh to empty subvolumes (subvolid=5)..."
sudo umount -R "${MNT_USB}"
sudo rmdir "${MNT_USB}"

sudo mkdir -p "${MNT_BTRFS}"
sudo mount -o subvolid=5 "/dev/${VG_NAME}/root" "${MNT_BTRFS}"
if [ -e "${MNT_BTRFS}/@fresh" ]; then
	sudo btrfs subvolume delete "${MNT_BTRFS}/@fresh"
fi
if [ -e "${MNT_BTRFS}/@" ]; then
	sudo btrfs subvolume list -o "${MNT_BTRFS}/@" | cut -f9 -d' ' | sort -r | while read -r subvol; do
		sudo btrfs subvolume delete "${MNT_BTRFS}/${subvol}"
	done
	sudo btrfs subvolume delete "${MNT_BTRFS}/@"
fi
sudo btrfs subvolume create "${MNT_BTRFS}/@"
sudo btrfs subvolume snapshot -r "${MNT_BTRFS}/@" "${MNT_BTRFS}/@fresh"
sudo umount "${MNT_BTRFS}"
sudo rmdir "${MNT_BTRFS}"

echo "==> Done! ${HOST} is updated and cleanly locked."
