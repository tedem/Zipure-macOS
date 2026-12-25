# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Clean ZIP archives of macOS clutter (`__MACOSX`, `._*` files, and `.DS_Store`) and, if you choose, Windows and disk leftovers, without recompressing anything. The original archive is never changed: The cleaned copy is saved next to it or in a folder you choose, as `Name-cleaned.zip`.
- Every cleaned archive is reopened and checked before it's kept: Each file is unpacked and its checksum compared, and password-protected files are compared byte for byte.
- A preview of each archive as a tree, with what will be removed and kept, search, and filters.
- Recommended, Thorough, and Custom cleaning profiles.
- Cleaning many archives at once, from the window, the Dock icon, or Open With in the Finder.
- Results of each cleaning, and a history window (⌘Y) of past cleanings.
- Warnings for password-protected files and for paths that point outside the archive, a check for free disk space, and limits against compression bombs.
- English and Turkish.

[Unreleased]: https://github.com/tedem/Zipure-macOS/commits/main
