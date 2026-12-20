# MacCleaner

A native macOS SwiftUI app that helps you find junk, review large files, and spot files you haven't used in a while — then reclaim space safely.

## Features

- **Dashboard** — disk usage ring, junk breakdown, session totals, and a one-click Smart Scan.
- **Junk Cleaner** — scans application caches, Homebrew cache, logs, Trash, Xcode Derived Data, Xcode Device Support, Simulator caches, npm cache, Gradle cache, and saved application state. Expand any category to inspect its largest items before cleaning.
- **Large Files** — finds files above a configurable threshold (50 MB – 1 GB), with sorting, multi-select, Reveal in Finder, and Move to Trash.
- **Unused Files** — finds files not opened or modified in 90 days – 2 years and above a minimum size (10 MB – 500 MB).
- **Safe by design** — personal files are moved to the Trash, never deleted permanently. Junk is only removed after a confirmation that explains exactly what will happen.
- **Native and local** — SwiftUI + AppKit, no network access, no analytics, no telemetry.

## Requirements

- macOS 14 Sonoma or later
- Swift 6 toolchain (Xcode 16+ or Command Line Tools)

## Build and run

```bash
./scripts/build-app.sh
open dist/MacCleaner.app
```

Or build and launch in one step:

```bash
./scripts/run.sh
```

The build script produces:

- `dist/MacCleaner.app` — universal (`arm64` + `x86_64`), ad-hoc signed
- `dist/MacCleaner.zip` — zipped app bundle for sharing

For a faster native-only build:

```bash
UNIVERSAL=0 ./scripts/build-app.sh
```

### Create a DMG

```bash
./scripts/build-dmg.sh
```

This builds the app, then creates `dist/MacCleaner-1.0.0.dmg` with `MacCleaner.app` and an `Applications` shortcut for drag-and-drop installation. The script uses the built-in `hdiutil` tool and verifies the image checksum.

If the app is already built:

```bash
SKIP_BUILD=1 ./scripts/build-dmg.sh
```

### Installing

Drag `dist/MacCleaner.app` into `/Applications`. The app is ad-hoc signed but not notarized, so if Gatekeeper warns on first launch, right-click the app and choose **Open**.

## Tests

```bash
./scripts/test.sh
```

The test suite covers file-size calculation, symlink handling, junk scanning and cleaning, protected-root refusal, large-file filtering, unused-file date filtering, and Trash validation.

## Permissions

MacCleaner scans your home folder. macOS may ask for access to **Desktop**, **Documents**, and **Downloads** the first time you scan.

For the most complete results, grant **Full Disk Access**:

1. Open **System Settings → Privacy & Security → Full Disk Access**.
2. Enable **MacCleaner**.
3. Return to MacCleaner and scan again.

The sidebar has a **Full Disk Access** button that opens the right settings pane.

## Safety model

- **Junk cleaning** permanently removes the *contents* of known cache/log roots. The root folders themselves are kept. Protected roots such as your home folder, `~/Library`, `~/Desktop`, `~/Documents`, `~/Downloads`, `~/Movies`, `~/Music`, `~/Pictures`, and `~/Applications` are refused.
- **Large and unused files** are validated as regular, non-symlink files inside your home folder and outside `~/Library` and `~/.Trash`, then moved to the Trash with `NSWorkspace.recycle`.
- **Trash must be emptied to reclaim space.** After moving files to the Trash, use **Junk Cleaner → Trash** to permanently remove them.
- No administrator privileges are requested. System caches, external volumes, and Time Machine snapshots are not touched.

## What counts as junk

| Category | Location |
| --- | --- |
| Application Caches | `~/Library/Caches` (excluding Homebrew) |
| Homebrew Cache | `~/Library/Caches/Homebrew` |
| Logs & Crash Reports | `~/Library/Logs` |
| Trash | `~/.Trash` |
| Xcode Derived Data | `~/Library/Developer/Xcode/DerivedData` |
| Xcode Device Support | `~/Library/Developer/Xcode/{iOS,watchOS,tvOS,visionOS} DeviceSupport` |
| Simulator Caches | `~/Library/Developer/CoreSimulator/Caches` |
| npm Cache | `~/.npm/_cacache` |
| Gradle Cache | `~/.gradle/caches` |
| Saved Application State | `~/Library/Saved Application State` |

## What counts as unused

A file is listed as unused when it is at least the selected minimum size and its most recent access or modification date is older than the selected period.

Large-file and unused-file scans skip:

- hidden files and folders (including `~/Library`)
- app bundles and other packages
- dependency and build folders: `node_modules`, `Pods`, `Carthage`, `vendor`, `target`, `venv`, `virtualenv`, `__pycache__`, `bower_components`, `DerivedData`, `build`, `dist`, `out`, `coverage`

## Developer flags

These are useful for testing and automation:

```bash
open -n dist/MacCleaner.app --args --section dashboard --autoscan
open -n dist/MacCleaner.app --args --section junk --autoscan
open -n dist/MacCleaner.app --args --section largeFiles --autoscan
open -n dist/MacCleaner.app --args --section unusedFiles --autoscan
```

`--section` accepts `dashboard`, `junk`, `largeFiles`, or `unusedFiles`. `--autoscan` starts the scan for the selected section.

## Project layout

```text
Sources/
  MacCleanerCore/       Scanning, cleaning, safety validation, formatting
  MacCleaner/           SwiftUI app, views, components, app model
Tests/
  MacCleanerCoreTests/  Swift Testing suite for the core
Resources/
  Info.plist            App bundle metadata
  AppIcon.icns          Generated app icon
scripts/
  build-app.sh          Build and assemble dist/MacCleaner.app
  build-dmg.sh          Build and package dist/MacCleaner-<version>.dmg
  run.sh                Build and launch
  test.sh               Run the test suite
  make-icon.swift       Draw the icon artwork
  make-icns.sh          Generate AppIcon.icns
```

## Limitations

- Scans the current user's home folder only; external volumes and system-wide caches are not scanned.
- "Unused" is a heuristic based on last access and modification dates. Always review the list before moving files to the Trash.
- APFS snapshots and Time Machine local snapshots are not included in the disk-usage calculation.
- Moving files to the Trash does not immediately free disk space until the Trash is emptied.
