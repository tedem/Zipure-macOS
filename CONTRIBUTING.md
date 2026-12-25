# Contributing

The [shared contributing rules](https://github.com/tedem/.github/blob/main/CONTRIBUTING.md) hold here: signing, commit messages, writing style, types, branches, pull requests, and releases. This file adds only what Zipure needs.

## Setup

You need macOS 15 or newer, [Xcode](https://developer.apple.com/xcode/) 26 or newer (it brings Swift, `swift-format`, and Icon Composer), [Node.js](https://nodejs.org) 22.22.1 or newer for the Git hooks, and Git.

```bash
npm install
npm run prepare
```

Open `Zipure.xcodeproj` in Xcode and run the app (⌘R).

`.npmrc` turns off the install scripts of npm, so `npm run prepare` sets up the Git hooks. They run [Solo](https://github.com/tedem/solo) with the settings in `solo.config.js`:

- **pre-commit:** looks for secrets, conflict markers, debug leftovers, whitespace errors, clashing file names, files over 5 MB, a lock file that doesn't fit, a made-up author's address, and a branch name of another form. It also checks the writing style of the lines a commit adds to Markdown and text files. Then it formats the staged Swift files with `swift-format`.
- **commit-msg:** checks the message.
- **pre-push:** stops a push that rewrites `main`, looks for merges, unfinished or unsigned commits, and refused messages, checks a version tag, then runs `npm run check`.

`npm run prepare` also writes `AGENTS.md`, `CLAUDE.md`, and `GEMINI.md` for AI agents. None of them is in the repository.

There is no CI: These checks run on your computer only.

- `npm run check`: runs `swift-format`, the engine tests, and the app build, and changes nothing.
- `npm run fix`: formats the Swift code.

## Project structure

```text
.github/assets/            The social preview and the logo
Config/                    Info.plist additions and entitlements
Packages/ZipureKit/        The engine as a Swift package (a link to the app's engine) and its tests
Zipure/
  App/                     Entry point, menus, windows, Dock and Finder file opening
  Components/              Reusable views: profile picker, error details, tags
  Models/                  Archive queue item, file tree, preferences
  Resources/               App icon (Icon Composer), assets, String Catalog, privacy manifest
  Services/                CleanerStore, FileAccessCoordinator, HistoryStore
  Services/ArchiveEngine/  The ZIP engine, with no UI: scan, rules, write, verify
  Utilities/               App info, display helpers
  Views/                   Home, archive list, preview tree, results, history, settings
scripts/                   Release, app icon, and icon preview scripts
solo.config.js             The checks of commits and pushes
```

Zipure keeps its settings in `UserDefaults` and its history in `History.json`, both inside the app's sandbox container, `~/Library/Containers/dev.tedem.Zipure`.

## Code

- **Swift:** Swift 6 with strict concurrency. The app's code runs on the main actor by default, and the engine is `nonisolated`. `.swift-format` sets the style: 4 spaces, 100 columns.
- **Engine:** `Zipure/Services/ArchiveEngine/` imports no SwiftUI or AppKit, so it builds as `ZipureKit`, and its tests run with `swift test`. A change to how archives are read, written, or verified comes with a test in `Packages/ZipureKit/Tests/`.
- **Original archives:** Zipure never changes or moves the archive it reads, and never leaves a partial file behind: Output is written to a temporary file, verified, then moved into place.
- **Dependencies:** none beyond Apple's frameworks and zlib. A new one needs a good reason.
- **UI text:** Every string people see goes through the String Catalog, with the English text as the key, and gets its Turkish in `Zipure/Resources/Localizable.xcstrings`.
- **App icon:** `scripts/make-icon.py` generates the Liquid Glass icon (`Zipure/Resources/AppIcon.icon`), and `scripts/preview-icon.sh` shows it in every appearance. It can also be opened in Icon Composer. On macOS 15, Xcode builds a flat one from it.

### Engine tests

They cover Finder (`ditto`) and Info-ZIP archives, ZIP64 archives and ones with 70,000 entries, large files with progress and cancellation, password-protected archives, Turkish and emoji file names (UTF-8 and CP437), path traversal, damaged data (CRC mismatch), compression bombs, low disk space, and an unchanged SHA-256 of the original. Every result is checked with `unzip -t` and extracted with `ditto`.

```bash
swift test --package-path Packages/ZipureKit
```

## Commit messages

Solo checks them with its `strict` style. `solo.config.js` tells `type-fits-files` where this project keeps its files. To check a message before committing, name the files of the commit:

```bash
echo "fix: keep folder bookmark after restart" | COMMIT_FILES="Zipure/Services/FileAccessCoordinator.swift" npx --no solo commit-msg
```

A verb or a name the rules don't know is added in `solo.config.js` (`subject-starts-with-verb` or `names-spelled-by-makers`, `add`) in the commit that first needs it.

### Choosing the type

The shared rules decide. Here, "whoever uses the project" is a person who cleans archives with the app:

- **The app's code** is `Zipure/` and `Config/`. A commit that changes it is never a `chore`.
- **Settings and the String Catalog** take the type of their effect: A new setting or a default changed on purpose is `feat`, and a wrong default or phrase is `fix`.
- **What is breaking:** a change people have to act on beyond installing the new version, such as a removed or renamed setting, a removed feature, or a setting they have to choose again.
- **How the app is built** (`Zipure.xcodeproj/`, `Packages/ZipureKit/Package.swift`, `scripts/release.sh`) is `build`.
- **The social preview and tools that only check the code** (`.github/assets/`, `solo.config.js`, `.swift-format`) are `chore`.

`Zipure.xcodeproj/project.xcproj` holds the version and the bundle settings (identifier, copyright, signing), so `solo.config.js` counts it both as a file of the release and as the app's code.

## Releases

The release commit changes only these files:

- `Zipure.xcodeproj/project.xcproj`: `MARKETING_VERSION`, and `CURRENT_PROJECT_VERSION` raised by one
- `package.json` and `package-lock.json`: `version`
- `CHANGELOG.md`: the notes of the version with its date

`npx solo release` shows the next version, the tag message, and the notes. Read the notes over before using them: A subject is written for whoever reads the code.

After the push, the owner builds the DMG on their own Mac:

```bash
scripts/release.sh dmg        # Developer ID signed, notarized DMG
scripts/release.sh appstore   # App Store package for Transporter (UPLOAD=1 uploads directly)
scripts/release.sh all        # both
```

The script runs the tests, archives a universal build, signs it with Developer ID, notarizes and staples it, and leaves `Zipure-1.0.0.dmg` in `build/release/`. It needs a Developer ID Application certificate and the `ZipureNotary` profile of notarytool, as the top of the script says.

The owner makes the release by hand, so that it shows who made it: a draft on `main`, named after the tag. Its notes are the version's section of `CHANGELOG.md` without the heading.

```bash
gh release create v1.0.0 --draft --verify-tag --target main --title v1.0.0 --notes-file build/release/release-notes-1.0.0.md build/release/Zipure-1.0.0.dmg
```

Download the DMG from the draft, open it, and check that macOS opens the app without a warning. Then publish the draft:

```bash
gh release edit v1.0.0 --draft=false --latest
```

The download link in `README.md` points at the latest published release, so a release reaches people only once it's published.
