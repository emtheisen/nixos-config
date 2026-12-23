#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
	echo "Usage: $0 <flake-host> <target-ssh> [username]"
	echo "Example: $0 capybara nixos@192.168.1.50 etheisen"
	exit 1
fi

HOST="$1"
TARGET="$2"
USER="${3:-etheisen}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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
chmod 0600 "$EXTRA_FILES/persist/passwords/"*

# Stage a clean copy of nixos-config into the user's Projects directory on first boot
DEST_REPO="$EXTRA_FILES/home/$USER/Projects/nixos/nixos-config"
mkdir -p "$(dirname "$DEST_REPO")"
git -C "$REPO_ROOT" archive --format=tar HEAD | (mkdir -p "$DEST_REPO" && tar -xf - -C "$DEST_REPO")

echo "Deploying .#$HOST to $TARGET..."
nix run github:nix-community/nixos-anywhere -- \
	--flake "$REPO_ROOT#$HOST" \
	--disk-encryption-keys /tmp/secret.key "$LUKS_KEY" \
	--extra-files "$EXTRA_FILES" \
	--target-host "$TARGET"
