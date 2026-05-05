#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "→ swift build -c release"
swift build -c release

BIN_PATH=""
for candidate in \
  ".build/release/Vault" \
  ".build/arm64-apple-macosx/release/Vault" \
  ".build/x86_64-apple-macosx/release/Vault"
do
  if [[ -x "$candidate" ]]; then
    BIN_PATH="$candidate"
    break
  fi
done

if [[ -z "$BIN_PATH" ]]; then
  BIN_PATH="$(find .build -type f -path "*/release/Vault" | head -n 1 || true)"
fi

if [[ -z "$BIN_PATH" || ! -x "$BIN_PATH" ]]; then
  echo "Could not find release binary for Vault." >&2
  exit 1
fi

echo "→ Copying binary into Vault.app"
cp "$BIN_PATH" "dist/Vault.app/Contents/MacOS/Vault"

echo "→ Ad-hoc codesign (so the menu bar app can run on this machine)"
codesign --force --deep --sign - "dist/Vault.app" >/dev/null

echo "→ Building DMG"
rm -rf "dist/dmgroot"
mkdir -p "dist/dmgroot"
cp -R "dist/Vault.app" "dist/dmgroot/Vault.app"
ln -s /Applications "dist/dmgroot/Applications"

rm -f "Vault.dmg"
hdiutil create -volname "Vault" -srcfolder "dist/dmgroot" -ov -format UDZO "Vault.dmg" >/dev/null

echo "✓ Created $ROOT_DIR/Vault.dmg"
