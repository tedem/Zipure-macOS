# Zipure for Mac

![Zipure: clean ZIP archives of __MACOSX, ._ files and .DS_Store without recompressing, with every result verified and the original untouched](.github/assets/banner.jpg)

**Clean archives. Keep what matters.**

A macOS app that removes system clutter from ZIP archives — `__MACOSX` folders, `._*` files,
`.DS_Store` and, if you want, Windows and disk leftovers — **without recompressing anything and
without ever changing the original archive**.

Free and open source. Made by [tedem](https://tedem.dev).

## Download

Get the latest signed and notarized DMG from
[Releases](https://github.com/tedem/Zipure-macOS/releases/latest). Requires macOS 15 or later.

## Privacy

Zipure works entirely on your Mac. It has no network access, collects no data and has no
analytics. It only reads the archives you give it, and only writes the cleaned copy where you
choose. The cleaning history is a local file you can clear at any time.

## Features

- **Original is never touched** — the cleaned archive is always a new file (`Photos-cleaned.zip`).
  It is written to a temporary file, reopened and verified, and only then moved into place.
  Cancelling or an error never leaves a partial file behind.
- **Verified output** — every kept entry that is stored or deflated is decompressed and checked
  against its CRC-32. Password-protected entries and unusual compression methods are compared
  byte for byte with the original instead. If verification fails, no output is kept and a clear
  error is shown.
- **Preview first** — the full archive tree with size, kind and a *Remove* / *Keep* tag for
  every item, with search and All / Remove / Keep filters.
- **Profiles** — *Recommended* (macOS metadata only), *Thorough* (everything) or *Custom*.
  The last used profile is remembered.
- **Batch processing** — drop many archives (or folders of them) on the window or the Dock icon,
  or use *Open With* in the Finder. Progress shows the current archive and *n of m*.
- **Results and history** — what was removed, where the result is and how big it is; a local
  history window (⌘Y) of past cleanings and errors, which can be cleared at any time.
- **Safety limits** — compression-bomb protection during verification, a limit on entry count and
  central-directory size, a free-space check before writing, and warnings for password-protected
  entries and for paths that try to escape the archive folder (`../`, absolute paths). Zipure
  never extracts files.
- **Byte-for-byte copying** — kept entries are copied as-is, which keeps compression, timestamps,
  permissions, comments and encryption. ZIP64, data descriptors, self-extractors, UTF-8 and CP437
  names are supported.
- English and Turkish; App Sandbox and Hardened Runtime, no network access, no dependencies.

| Category | Removes | Default |
| --- | --- | --- |
| Resource forks | `__MACOSX/`, `._*` | On |
| Finder metadata | `.DS_Store`, `Icon\r` | On |
| System folders | `.Spotlight-V100`, `.Trashes`, `.fseventsd`, `.TemporaryItems`, … | Optional |
| Windows metadata | `Thumbs.db`, `ehthumbs.db`, `desktop.ini`, `$RECYCLE.BIN` | Optional |

## Settings

- Cleaning profile and categories
- Default output folder: ask each time, or a folder chosen once (remembered with a
  security-scoped bookmark)
- File-name suffix (default `-cleaned`)
- Ask for confirmation before cleaning, show results, show in Finder when done

## Project layout

```
Zipure/
  App/                     Entry point, menus, windows, Dock/Finder file opening
  Views/                   Home, archive list, preview tree, results, history, settings
  Components/              Reusable views: profile picker, error details, tags
  Models/                  Archive queue item, file tree, preferences
  Services/                CleanerStore, FileAccessCoordinator, HistoryStore
  Services/ArchiveEngine/  UI-free ZIP engine (also built as the ZipureKit package)
                           ArchiveScanner · CleanupRuleEngine · ArchiveWriter ·
                           IntegrityValidator · CleaningService
  Utilities/               App info, display helpers
  Resources/               App icon (Icon Composer), assets, String Catalog, privacy manifest
Config/                    Info.plist additions, entitlements
Packages/ZipureKit/        The engine as a Swift package, with its tests (Tests/)
scripts/release.sh         Archive → Developer ID → notarize → DMG
```

## Building and testing

Open **`Zipure.xcodeproj`** in Xcode and run (⌘R), or:

```bash
xcodebuild -project Zipure.xcodeproj -scheme Zipure build
```

Engine tests (Swift Testing):

```bash
swift test --package-path Packages/ZipureKit
```

The tests cover the roadmap's test matrix: Finder (`ditto`) and Info-ZIP archives, ZIP64 and
70,000-entry archives, large files with progress and cancellation, password-protected archives,
Turkish and emoji file names (UTF-8 and CP437), path traversal, damaged data (CRC mismatch),
compression bombs, low disk space, and an unchanged SHA-256 of the original. Every result is
checked with `unzip -t` and extracted with `ditto`.

## Releasing

```bash
scripts/release.sh dmg        # Developer ID signed, notarized DMG for tedem.dev
scripts/release.sh appstore   # App Store package for Transporter (UPLOAD=1 uploads directly)
scripts/release.sh all        # both
```

The script runs the tests, archives a universal (Apple silicon + Intel) Release build and checks
the signature, sandbox and Hardened Runtime. Requirements are listed at the top of the script.
Raise the version and build number in Xcode before each release.

The app icon is a Liquid Glass icon (`Zipure/Resources/AppIcon.icon`), generated by
`scripts/make-icon.py` and previewed in every appearance with `scripts/preview-icon.sh`. It can
also be opened and fine-tuned in Icon Composer. On macOS 15 Xcode builds a flat fallback from it.

## Contributing

Bug reports, ideas and translations are welcome: please open an
[issue](https://github.com/tedem/Zipure-macOS/issues) first.
[CONTRIBUTING.md](CONTRIBUTING.md) explains the setup, the checks and how commit messages are
written.

## License

Zipure is released under the [MIT License](LICENSE).

---

© 2026 [tedem](https://tedem.dev). Released under the [MIT License](LICENSE).
