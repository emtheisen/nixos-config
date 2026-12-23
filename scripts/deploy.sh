#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
	echo "Usage: $0 <flake-host> <target-ssh>"
	echo "Example: $0 capybara nixos@192.168.1.50"
	exit 1
fi

HOST="$1"
TARGET="$2"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Read username and flakeDir directly from hostSpec in flake.nix
USER="$(nix eval --raw "$REPO_ROOT#nixosConfigurations.$HOST._module.specialArgs.hostSpec.username")"
FLAKE_DIR="$(nix eval --raw "$REPO_ROOT#nixosConfigurations.$HOST._module.specialArgs.hostSpec.flakeDir")"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

EXTRA_FILES="$TMP_DIR/extra-files"
LUKS_KEY="$TMP_DIR/luks.key"

mkdir -p "$EXTRA_FILES/persist/passwords"
chmod 0700 "$EXTRA_FILES/persist/passwords"

read -rsp "Enter LUKS disk encryption passphrase: " LUKS_PASS
echo
printf '%s' "$LUKS_PASS" >"$LUKS_KEY"
chmod 0600 "$LUKS_KEY"

echo "Set password for root:"
mkpasswd -m yescrypt >"$EXTRA_FILES/persist/passwords/root"

echo "Set password for $USER:"
mkpasswd -m yescrypt >"$EXTRA_FILES/persist/passwords/$USER"
chmod 0600 "$EXTRA_FILES/persist/passwords/root" "$EXTRA_FILES/persist/passwords/$USER"

# Stage a clean copy of nixos-config into hostSpec.flakeDir on first boot
DEST_REPO="$EXTRA_FILES$FLAKE_DIR"
mkdir -p "$(dirname "$DEST_REPO")"
git -C "$REPO_ROOT" archive --format=tar HEAD | (mkdir -p "$DEST_REPO" && tar -xf - -C "$DEST_REPO")

echo "Deploying .#$HOST ($USER -> $FLAKE_DIR) to $TARGET..."
nix run github:nix-community/nixos-anywhere -- \
	--flake "$REPO_ROOT#$HOST" \
	--disk-encryption-keys /tmp/secret.key "$LUKS_KEY" \
	--extra-files "$EXTRA_FILES" \
	--target-host "$TARGET"
