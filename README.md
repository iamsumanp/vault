# Vault

Native macOS menu bar app for instant keyboard-driven access to pinned files,
pinned folders, smart folders, and frecent files.

- **Menu bar pill** with icon + "Vault" label
- **⌃Space** toggles a 320×520 floating panel
- **⌃1…⌃9** opens the slot-assigned file system-wide
- **⌃G** cycles groups (Work / Personal / …)
- **Pinned files / folders / smart folders / frecent** in a single panel
- Drag-and-drop from Finder to pin
- Per-group app context auto-switching

## Stack

- Swift 5.9, SwiftUI + AppKit
- Pure Swift Package Manager (no Xcode project)
- macOS 13+

## Run

```bash
./scripts/run.sh
```

Builds, copies the binary into `dist/Vault.app/Contents/MacOS/`, ad-hoc signs,
and `open`s the bundle. The bundle has `LSUIElement=YES` so it appears only in
the menu bar (no Dock icon).

To force a release build:

```bash
./scripts/run.sh -c release
```

To stop:

```bash
pkill -x Vault
```

## Build a DMG

```bash
./scripts/build_dmg.sh
```

Produces `Vault.dmg` at the project root, with an `/Applications` shortcut
inside.

## Permissions

For global hotkeys (⌃Space, ⌃1…9, ⌃G) to work:

> System Settings → Privacy & Security → Accessibility → enable Vault

The first launch will prompt automatically.

## Config location

Persisted to `~/Library/Application Support/Vault/config.json`.

## Project layout

```
Package.swift
Sources/Vault/
  App/         # AppDelegate, status bar, panel controller, entry point
  Models/      # Group / PinnedItem / SmartFolder / FrecentEntry / VaultConfig
  Services/    # Persistence, Store (ObservableObject), GlobalHotkeyManager
  UI/          # DesignSystem, RootPanelView, zone views, settings
dist/
  Vault.app/   # Pre-built bundle skeleton (Info.plist, PkgInfo)
scripts/
  run.sh
  build_dmg.sh
```
