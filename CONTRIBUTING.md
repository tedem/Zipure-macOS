# Contributing

## Commit messages

Commits follow [Conventional Commits](https://www.conventionalcommits.org/). `commitlint.config.js` checks most of the rules below on every commit, with [`@tedem/commitlint-plugin-copyedit`](https://github.com/tedem/commitlint-plugin-copyedit): the form of the message, and these:

- **The type fits the files:** a `docs` commit changes only Markdown or comments, a `chore` neither the app's code nor its tests, and so on, as [Choosing the type](#choosing-the-type) says. A commit that fails this is either the wrong type or two changes to split.
- **The subject starts with a verb:** from the plugin's list. A verb missing there is added in `commitlint.config.js` (`subject-starts-with-verb`, `add`) in the same commit.
- **Names keep their spelling,** from the plugin's list and the project's own names in `commitlint.config.js`.
- **Code is in backticks:** file names, commands, calls, static members, variables and flags.
- **No commit hashes or "sync with", "upstream", "cherry-pick".**
- **No articles** and **American English**, as below.

Some rules stay with whoever writes the message: which of `feat`, `fix`, `refactor` and `perf` fits, whether `style` is formatting only, whether code the plugin does not spot (hooks, classes, settings, values) is in backticks, whether a body says something the diff cannot, and whether the rest of the subject reads well.

It reads the staged files. To check a message before staging, name the files of the commit:

```bash
echo "fix: keep folder bookmark after restart" | COMMIT_FILES="Zipure/Services/FileAccessCoordinator.swift" npx commitlint
```

To check a commit already made, such as a message rewritten in history, name the commit; its own files and diffs are read:

```bash
git log -1 --format=%B 394c89a | COMMIT_REF=394c89a npx commitlint
```

```text
type: subject

Optional body: why the change was made, wrapped at 72 characters.

Optional-Footer: value
```

- **Header:** at most 50 characters. Most commits are the header alone.
- **Subject:** imperative mood ("add", not "added"), lowercase, no trailing period.
- **Names keep their spelling:** products and tools are written the way their makers write them, even mid-subject (Zipure, Swift, SwiftUI, Xcode, macOS, but npm).
- **Say what changed, not where it came from:** a change taken from upstream (another project's code) is described as this project's own change, without commit hashes or "sync with …" (`fix: keep ZIP64 offsets after cleaning`).
- **No articles:** leave out _a_, _an_ and _the_ ("fix: skip empty folders in preview").
- **American English:** _color_, _center_, _behavior_, _gray_, _license_, _organize_, _canceled_, never _colour_, _centre_, _behaviour_, _grey_, _licence_, _organise_ or _cancelled_ ("fix: keep window behavior on close"). The same goes for the body.
- **Code in backticks:** anything written exactly as it is typed or read in code (``fix: read `__MACOSX` entries in ZIP64 archives``):
  - file names, extensions, folders and paths: `ArchiveWriter.swift`, `.xcstrings`, `Zipure/Services/ArchiveEngine/`
  - package and target names: `ZipureKit`, `@commitlint/cli`
  - commands and scripts: `npm run check`, `swift test`, `scripts/release.sh`
  - functions, methods, types and modules: `scan(_:)`, `CleanerStore`, `CleanupRule.resourceForks`
  - variables, constants, settings and keys: `outputSuffix`, `defaultSuffix`, `CFBundleIdentifier`
  - flags and options: `--strict`, `--no-verify`
  - literal values and ZIP signatures: `true`, `nil`, `0x06054b50`
  - error messages copied from a log or the terminal
- **Not in backticks:** names of products, services and companies (Zipure, Xcode, Icon Composer, and npm as a tool, but `npm install` as a command), version numbers (v3) and URLs.
- **No scope:** `feat: …`, never `feat(engine): …`; the type and subject say enough for a project this size.
- **Breaking changes:** `!` after the type (`feat!: …`), a `BREAKING CHANGE:` footer, or both.

### Body and footer

Only when they add something the header and the diff cannot say; never to repeat the subject or list the changed files.

- **Body**, after a blank line, when the reason is not obvious: why this way and not another, a trade-off, a step someone has to take after pulling (run a command), or a side effect worth knowing. Plain prose, wrapped at 72 characters.
- **Footer**, after a blank line, as `Token: value` lines (`BREAKING CHANGE` keeps its space):
  - `BREAKING CHANGE: …` says what breaks and how to move on.
  - `Refs: #12`, `Closes: #12` link an issue.
  - `Co-authored-by: Name <email>` credits someone who wrote part of the change.

### Types

The [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) specification defines only `feat` and `fix`; the other types come from [`@commitlint/config-conventional`](https://github.com/conventional-changelog/commitlint/tree/master/%40commitlint/config-conventional), which this project extends, and before it from the [Angular commit guidelines](https://github.com/angular/angular/blob/main/contributing-docs/commit-message-guidelines.md). The table keeps their meaning; the notes under it say how it applies here.

| Type       | Use for                                                                                    |
| ---------- | ------------------------------------------------------------------------------------------ |
| `feat`     | New functionality, or a deliberate change to how the app behaves                           |
| `fix`      | A bug fix: the app did something wrong, or a value was wrong                               |
| `refactor` | A change to the app's code or tests that neither fixes a bug nor adds a feature            |
| `perf`     | A change to the app's code made for speed or lower resource use                            |
| `docs`     | Documentation only: `README.md`, `CONTRIBUTING.md`, comments                               |
| `test`     | Tests only: new tests, or tests corrected, while the app's code stays as it is             |
| `style`    | Formatting only (whitespace, ordering, quotes), what `npm run fix` would change            |
| `build`    | Releases, dependencies and how the app is built (Xcode project, `Package.swift`, npm)      |
| `ci`       | Automation scripts (`.github/workflows/`)                                                  |
| `chore`    | Anything else that touches neither the app's code nor its tests: tooling and its config    |

### Choosing the type

The type follows what the change does, not which file it touches. Ask, in this order, and take the first answer that fits:

1. Does someone using Zipure get something new, or something different on purpose? `feat`
2. Did the app do something wrong before, and not now? `fix`
3. Is it the same behavior, only faster or lighter? `perf`
4. Is it the same behavior, in different code: renamed, moved, merged, split or removed? `refactor`
5. Is it only documentation, only tests, only formatting? `docs`, `test`, `style`
6. Is it a release, a dependency, or how the app is built? `build`, `ci`
7. Nothing above, and neither the app's code (`Zipure/`, `Config/`) nor its tests (`Packages/ZipureKit/Tests/`) change? `chore`

`Zipure.xcodeproj` holds the version, so `commitlint.config.js` counts it as a release file ([Releases](#releases)): a `build` commit may change it. A `feat` or `fix` that changes `project.xcproj` (the copyright, a bundle setting) also changes a file of the app.

`Packages/ZipureKit/Sources/ZipureKit` is a link to `Zipure/Services/ArchiveEngine`, so the engine has one copy: a change to it is a change to the app.

#### `refactor` or `chore`

`@commitlint/config-conventional` describes `chore` as changes "that don't modify src or test files". So a commit that changes the app's code or tests is never a `chore`, however routine it feels:

- removing code nobody runs any more (an old command, a one-off migration): `refactor`
- renaming types, functions or files without changing what the app does: `refactor`
- updating the settings of a tool that only checks the code (`commitlint.config.js`, `lint-staged.config.js`, `.editorconfig`): `chore`
- `.gitignore`, editor settings and local scripts used only while working on the project: `chore`

Removing something people still use (a setting, a feature, a CLI command) changes behavior: that is `feat`, marked as a breaking change when someone has to act on it.

#### Settings and translations

The settings (`Preferences.swift`, `SettingsView.swift`) and the translations (`Localizable.xcstrings`) change what people see, so they take the type of their effect:

- a new setting, or a deliberate change to a default or its wording: `feat`
- a default or a phrase that was wrong: `fix`
- a renamed setting key that loses what people chose: `feat` marked as a breaking change

#### One commit, one change

- When a change does two things (a fix and a refactor), split it into two commits. If it cannot be split, the type follows the main intent, and the body names the other part.
- Each commit stands on its own: `npm run check` passes and the app runs at every commit, not only at the last one.
- `git mv` and `git rm` stage their change at once. Before committing part of the work, check `git diff --cached --stat` for renames and deletions that belong to the next commit, and move them out with `git restore --staged <path>`.

#### Pushed history stays

- The rules apply from the day they change. A commit that kept the rules of its day stays as it is when a rule is added or tightened later.
- A type or message found wrong after the push stays too; the next commit of that kind gets it right.
- Pushed history is rewritten only to take out what must not be there: a secret, personal data, or a file committed by mistake (a build, a dump). Rotate a leaked secret first, since a rewrite does not unpublish it.

### Examples

```text
feat: add German translation
fix: keep preview tree inside window
feat: remove `Thumbs.db` in Recommended profile
perf: read central directory in one pass
build: release 1.1.0
build: update npm dependencies
chore: format Swift before commit
docs: update installation guide
refactor: move CRC check into `IntegrityValidator.swift`
```

With a body or a footer:

```text
fix: keep data descriptors of encrypted entries

Encrypted entries cannot be inflated to find where they end, so the
size from the central directory is used instead of the local header.
```

```text
feat: store output folder per profile

BREAKING CHANGE: choose the default output folder again once after
updating.
```

## Project structure

```text
Zipure/
  App/                     Entry point, menus, windows, Dock and Finder file opening
  Views/                   Home, archive list, preview tree, results, history, settings
  Components/              Reusable views: profile picker, error details, tags
  Models/                  Archive queue item, file tree, preferences
  Services/                CleanerStore, FileAccessCoordinator, HistoryStore
  Services/ArchiveEngine/  The ZIP engine, with no UI: scan, rules, write, verify
  Utilities/               App info, display helpers
  Resources/               App icon (Icon Composer), assets, String Catalog, privacy manifest
Config/                    Info.plist additions and entitlements
Packages/ZipureKit/        The engine as a Swift package (a link to the app's engine) and its tests
scripts/                   Release, app icon and icon preview scripts
```

Zipure keeps its settings in `UserDefaults` and its history in `History.json`, both inside the app's sandbox container, `~/Library/Containers/dev.tedem.Zipure`.

## Setup

You need macOS 15 or newer, [Xcode](https://developer.apple.com/xcode/) 26 or newer (it brings Swift, `swift-format` and Icon Composer), and [Node.js](https://nodejs.org) 22.12 or newer for the Git hooks.

```bash
npm install
npm run prepare  # installs the Git hooks
```

`.npmrc` turns off npm install scripts, so the hooks are installed by `npm run prepare`, not by `npm install`.

Open `Zipure.xcodeproj` in Xcode and run the app (⌘R).

## Git hooks

- **commit-msg:** checks the message with commitlint.
- **pre-commit:** formats staged Swift files with `swift-format`.
- **pre-push:** runs `npm run check`. Skip once with `git push --no-verify`.

## Code

```bash
npm run check   # swift-format, the engine tests and the app build, without changing files
npm run fix     # format the Swift code
```

- **Swift:** Swift 6 with strict concurrency; the app's code runs on the main actor by default, and the engine is `nonisolated`. `.swift-format` sets the style: 4 spaces, 100 columns.
- **Engine:** `Zipure/Services/ArchiveEngine/` imports no SwiftUI or AppKit, so it builds as `ZipureKit` and its tests run with `swift test`. A change to how archives are read, written or verified comes with a test in `Packages/ZipureKit/Tests/`.
- **Original archives:** Zipure never changes or moves the archive it reads, and never leaves a partial file behind: output is written to a temporary file, verified, then moved into place.
- **Dependencies:** none beyond Apple's frameworks and zlib. A new one needs a good reason.
- **UI text:** every string people see goes through the String Catalog, with the English text as the key, and gets its Turkish in `Zipure/Resources/Localizable.xcstrings`.

## Releases

Each release is a signed tag named after the version (`v1.0.0`) on the commit `build: release 1.0.0`. The tag message says what kind of changes the release holds, not what each one is: that is in `CHANGELOG.md` and the GitHub release notes.

The release commit changes only these files:

- `Zipure.xcodeproj/project.xcproj`: `MARKETING_VERSION`, and `CURRENT_PROJECT_VERSION` raised by one
- `package.json` and `package-lock.json`: `version`
- `CHANGELOG.md`: the version and the date of its heading

`commitlint.config.js` counts these as release files, so `build` fits them.

### Version

| Version | When                              | Example           |
| ------- | --------------------------------- | ----------------- |
| major   | A breaking change                 | `1.4.2` → `2.0.0` |
| minor   | A feature, and no breaking change | `1.0.0` → `1.1.0` |
| patch   | Only changes and fixes            | `1.0.0` → `1.0.1` |

A breaking change is one people have to act on beyond installing the new version: a removed or renamed setting, a removed feature, or a step such as choosing a setting again.

### Tag message

The message names the kinds of change in the release, always in this order:

| Kind     | Commits            | In the message |
| -------- | ------------------ | -------------- |
| Features | `feat`             | features       |
| Changes  | `perf`, `refactor` | changes        |
| Fixes    | `fix`              | fixes          |

A breaking change is not named: the version says there is one, and `CHANGELOG.md` says what breaks. It counts as the kind of its commit (`feat!` as a feature).

`docs`, `test`, `style`, `build`, `ci` and `chore` commits do not count: they leave the app as it works.

- A capital letter first, and no trailing period.
- The first release: `Initial release`
- One kind: `Features only`, `Changes only`, `Fixes only`
- Two kinds: `Features and fixes`, `Changes and fixes`
- Three kinds: `Features, changes, and fixes`

```bash
git tag -s v1.0.0 -m "Initial release"
git push origin v1.0.0
```

### GitHub release

The DMG is built on this Mac: `scripts/release.sh dmg` runs the tests, archives a universal build, signs it with Developer ID, notarizes and staples it, and leaves `Zipure-1.0.0.dmg` in `build/release/`. It needs a Developer ID Application certificate and the `ZipureNotary` notarytool profile, as the top of the script says.

The release is made by hand, so it shows who made it: a draft named after the tag (`v1.0.0`), with nothing before or after it, on `main`. Its notes are the version's section of `CHANGELOG.md` without the heading.

```bash
gh release create v1.0.0 --draft --verify-tag --target main --title v1.0.0 --notes-file build/release/release-notes-1.0.0.md build/release/Zipure-1.0.0.dmg
```

Download the DMG from the draft, open it and check that macOS opens the app without a warning. Then publish the draft:

```bash
gh release edit v1.0.0 --draft=false --latest
```

The README's download link points at the latest published release, so a release reaches people only once it is published.
