#!/usr/bin/env bash
# Build and run Vault as a proper .app bundle (so LSUIElement applies and the menu bar item shows).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

swift build "$@"

CONFIG="debug"
for arg in "$@"; do
  if [[ "$arg" == "-c" ]]; then CONFIG="next"; continue; fi
  if [[ "$CONFIG" == "next" ]]; then CONFIG="$arg"; fi
done

BIN_PATH=""
for candidate in \
  ".build/$CONFIG/Vault" \
  ".build/arm64-apple-macosx/$CONFIG/Vault" \
  ".build/x86_64-apple-macosx/$CONFIG/Vault"
do
  if [[ -x "$candidate" ]]; then BIN_PATH="$candidate"; break; fi
done

if [[ -z "$BIN_PATH" ]]; then
  BIN_PATH="$(find .build -type f -path "*/$CONFIG/Vault" | head -n 1 || true)"
fi

if [[ -z "$BIN_PATH" || ! -x "$BIN_PATH" ]]; then
  echo "Could not find $CONFIG binary for Vault." >&2
  exit 1
fi

cp "$BIN_PATH" "dist/Vault.app/Contents/MacOS/Vault"
codesign --force --deep --sign - "dist/Vault.app" >/dev/null 2>&1 || true

# Kill any prior instance, then launch fresh.
pkill -x Vault 2>/dev/null || true
open -a "$ROOT_DIR/dist/Vault.app"
echo "✓ Launched dist/Vault.app"
