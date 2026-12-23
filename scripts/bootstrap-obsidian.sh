#!/usr/bin/env bash
set -euo pipefail

# Usage: ./bootstrap-obsidian.sh <webdav-zip-url> <target-vault-dir> [username]

ZIP_URL="${1:-}"
VAULT_DIR="${2:-}"
WEBDAV_USER="${3:-}"

if [[ -z "$ZIP_URL" || -z "$VAULT_DIR" ]]; then
  echo "Usage: $0 <webdav-zip-url> <target-vault-dir> [username]"
  exit 1
fi

for cmd in curl unzip rsync; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required command '$cmd' is not installed."
    exit 1
  fi
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

ZIP_FILE="$TMP_DIR/template.zip"
EXTRACT_DIR="$TMP_DIR/extracted"

echo "Downloading template from $ZIP_URL..."
if [[ -n "$WEBDAV_USER" ]]; then
  curl -fSL -u "$WEBDAV_USER" "$ZIP_URL" -o "$ZIP_FILE"
else
  curl -fSL "$ZIP_URL" -o "$ZIP_FILE"
fi

mkdir -p "$EXTRACT_DIR"
unzip -q "$ZIP_FILE" -d "$EXTRACT_DIR"

# Handle zip archives that either wrap files in a .obsidian/ folder or place them at root
if [[ -d "$EXTRACT_DIR/.obsidian" ]]; then
  SOURCE_DIR="$EXTRACT_DIR/.obsidian"
else
  SOURCE_DIR="$EXTRACT_DIR"
fi

TARGET_OBSIDIAN="$VAULT_DIR/.obsidian"
mkdir -p "$TARGET_OBSIDIAN"

rsync -av \
  --exclude='workspace.json' \
  --exclude='workspace-mobile.json' \
  --exclude='plugins/remotely-save/data.json' \
  --exclude='.git*' \
  "$SOURCE_DIR/" "$TARGET_OBSIDIAN/"

echo "Done! Bootstrapped $TARGET_OBSIDIAN"

