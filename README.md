# Zipure for Mac

![Zipure: Cleans ZIP archives of system clutter on your Mac](.github/assets/social-preview.png)

**Clean archives. Keep what matters.**

A macOS app that removes system clutter from ZIP archives — `__MACOSX` folders, `._*` files,
`.DS_Store`, and, if you want, Windows and disk leftovers — **without recompressing anything and
without ever changing the original archive**.

Free and open source. Made by [tedem](https://tedem.dev).

## Download

No version is released yet. Until then, [build it from source](#building-and-testing). The first
signed and notarized DMG will be on the
[Releases](https://github.com/tedem/Zipure-macOS/releases) page. Zipure needs macOS 15 or newer.

## Privacy

Zipure works entirely on your Mac. It has no network access, collects no data, and has no
analytics. It only reads the archives you give it, and only writes the cleaned copy where you
choose. The cleaning history is a local file you can clear at any time.

## Features

- **Original is never touched** — the cleaned archive is always a new file (`Photos-cleaned.zip`).
  It is written to a temporary file, reopened, and verified, and only then moved into place.
  Canceling or an error never leaves a partial file behind.
- **Verified output** — every kept entry that is stored or deflated is decompressed and checked
  against its CRC-32. Password-protected entries and unusual compression methods are compared
  byte for byte with the original instead. If verification fails, no output is kept, and a clear
  error is shown.
- **Preview first** — the full archive tree with size, kind, and a **Remove** or **Keep** tag
  for every item, with search and the filters **All**, **Remove**, and **Keep**.
- **Profiles** — **Recommended** (macOS metadata only), **Thorough** (everything), or
  **Custom**. The last used profile is remembered.
- **Batch processing** — drop many archives (or folders of them) on the window or the Dock icon,
  or use **Open With** in the Finder. Progress shows the current archive and its number, such as "2 of 5".
- **Results and history** — what was removed, where the result is, and how big it is; a local
  history window (⌘Y) of past cleanings and errors, which can be cleared at any time.
- **Safety limits** — compression-bomb protection during verification, a limit on entry count and
  central-directory size, a free-space check before writing, and warnings for password-protected
  entries and for paths that try to escape the archive folder (`../`, absolute paths). Zipure
  never extracts files.
- **Byte-for-byte copying** — kept entries are copied as-is, which keeps compression, timestamps,
  permissions, comments, and encryption. ZIP64, data descriptors, self-extractors, and UTF-8
  and CP437 names are supported.
- English and Turkish; App Sandbox and Hardened Runtime, no network access, no dependencies.

| Category | Removes | Default |
| --- | --- | --- |
| Resource forks | `__MACOSX/`, `._*` | On |
| Finder metadata | `.DS_Store`, `Icon\r` | On |
| System folders | `.Spotlight-V100`, `.Trashes`, `.fseventsd`, `.TemporaryItems`, and similar | Optional |
| Windows metadata | `Thumbs.db`, `ehthumbs.db`, `desktop.ini`, `$RECYCLE.BIN` | Optional |

## Settings

- Cleaning profile and categories
- Default output folder: ask each time, or a folder chosen once (remembered with a
  security-scoped bookmark)
- File-name suffix (default `-cleaned`)
- Ask for confirmation before cleaning, show results, and show in Finder when done

## Building and testing

Open **`Zipure.xcodeproj`** in Xcode and run (⌘R), or:

```bash
xcodebuild -project Zipure.xcodeproj -scheme Zipure build
```

Engine tests (Swift Testing):

```bash
swift test --package-path Packages/ZipureKit
```

## Contributing

Bug reports, ideas, and translations are welcome: Please open an
[issue](https://github.com/tedem/Zipure-macOS/issues) first.
[CONTRIBUTING.md](CONTRIBUTING.md) explains the setup, the project structure, the checks,
and how releases are made.

## License

Zipure is released under the [MIT License](LICENSE).
