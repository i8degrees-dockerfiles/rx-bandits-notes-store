#!/usr/bin/env bash
set -euo pipefail

# Usage: ./package-obsidian-template.sh <master-vault-dir> [output-zip] [webdav-upload-url] [username]

VAULT_DIR="${1:-}"
OUTPUT_ZIP="${2:-./obsidian-template.zip}"
UPLOAD_URL="${3:-}"
WEBDAV_USER="${4:-}"

if [[ -z "$VAULT_DIR" ]]; then
  echo "Usage: $0 <master-vault-dir> [output-zip] [webdav-upload-url] [username]"
  exit 1
fi

SOURCE_OBSIDIAN="$VAULT_DIR/.obsidian"
if [[ ! -d "$SOURCE_OBSIDIAN" ]]; then
  echo "Error: '$SOURCE_OBSIDIAN' not found."
  exit 1
fi

for cmd in rsync zip; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required command '$cmd' is not installed."
    exit 1
  fi
done

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

STAGE_DIR="$TMP_DIR/.obsidian"
mkdir -p "$STAGE_DIR"

# Copy clean configuration, stripping local state, caches, and credentials
rsync -av \
  --exclude='workspace.json' \
  --exclude='workspace-mobile.json' \
  --exclude='plugins/remotely-save/data.json' \
  --exclude='plugins/*/data.json.bak' \
  --exclude='cache/' \
  --exclude='*.log' \
  --exclude='.git*' \
  "$SOURCE_OBSIDIAN/" "$STAGE_DIR/" >/dev/null

# Resolve absolute path for output zip before changing directory
ABS_OUTPUT_ZIP="$(realpath -m "$OUTPUT_ZIP")"
rm -f "$ABS_OUTPUT_ZIP"

(
  cd "$TMP_DIR"
  zip -qr "$ABS_OUTPUT_ZIP" .obsidian
)

echo "Created clean template archive: $ABS_OUTPUT_ZIP"

# Optional: Upload directly to WebDAV via HTTP PUT
if [[ -n "$UPLOAD_URL" ]]; then
  if ! command -v curl >/dev/null 2>&1; then
    echo "Error: 'curl' is required for WebDAV upload."
    exit 1
  fi
  echo "Uploading to $UPLOAD_URL..."
  if [[ -n "$WEBDAV_USER" ]]; then
    curl -fSL -u "$WEBDAV_USER" -T "$ABS_OUTPUT_ZIP" "$UPLOAD_URL"
  else
    curl -fSL -T "$ABS_OUTPUT_ZIP" "$UPLOAD_URL"
  fi
  echo "Upload complete!"
fi

