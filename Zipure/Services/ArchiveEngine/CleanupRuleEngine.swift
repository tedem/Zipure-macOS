//
//  CleanupRuleEngine.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// A category of unwanted entries that can be removed from an archive.
nonisolated enum CleanupRule: String, CaseIterable, Codable, Identifiable, Sendable {
    /// `__MACOSX/` folders and `._*` AppleDouble files created by the Finder.
    case resourceForks
    /// `.DS_Store` files and custom folder icons (`Icon\r`).
    case finderMetadata
    /// Volume-level folders such as `.Spotlight-V100`, `.Trashes`, and `.fseventsd`.
    /// Optional: They are usually junk, but not always, so they are off by default.
    case systemFolders
    /// `Thumbs.db`, `desktop.ini`, and `$RECYCLE.BIN` left behind by Windows. Optional.
    case windowsMetadata

    var id: String { rawValue }

    /// Only metadata that can be identified with certainty is removed by default.
    static let defaultRules: Set<CleanupRule> = [.resourceForks, .finderMetadata]

    /// Rules that are safe to turn on without the user reading an explanation first.
    var isEnabledByDefault: Bool {
        Self.defaultRules.contains(self)
    }

    private static let systemFolderNames: Set<String> = [
        ".Spotlight-V100",
        ".Trashes",
        ".fseventsd",
        ".TemporaryItems",
        ".DocumentRevisions-V100",
        ".AppleDouble",
        ".AppleDB",
        ".AppleDesktop",
        ".apdisk",
    ]

    private static let windowsFileNames: Set<String> = [
        "thumbs.db",
        "ehthumbs.db",
        "ehthumbs_vista.db",
        "desktop.ini",
    ]

    /// Returns `true` when an entry with the given path belongs to this category.
    func matches(path: String) -> Bool {
        let components = PathComponents.split(path)
        guard let name = components.last else {
            return false
        }

        switch self {
        case .resourceForks:
            return components.contains("__MACOSX") || (name.hasPrefix("._") && name.count > 2)
        case .finderMetadata:
            return name == ".DS_Store" || name == "Icon\r"
        case .systemFolders:
            return components.contains { Self.systemFolderNames.contains($0) }
        case .windowsMetadata:
            return Self.windowsFileNames.contains(name.lowercased())
                || components.contains { $0.uppercased() == "$RECYCLE.BIN" }
        }
    }
}

/// A named set of rules. The last used profile is remembered between launches.
nonisolated enum CleaningProfile: String, CaseIterable, Codable, Identifiable, Sendable {
    /// macOS metadata only: `__MACOSX`, `._*`, `.DS_Store`. The safe default.
    case recommended
    /// Everything Zipure knows about, including Windows files and volume folders.
    case thorough
    /// The rules the user picked in Settings.
    case custom

    var id: String { rawValue }

    /// The rules this profile applies; `custom` uses the given selection.
    func rules(custom: Set<CleanupRule>) -> Set<CleanupRule> {
        switch self {
        case .recommended: CleanupRule.defaultRules
        case .thorough: Set(CleanupRule.allCases)
        case .custom: custom
        }
    }
}

/// Matches entry paths against a set of cleanup rules.
nonisolated struct CleanupRuleEngine: Sendable {
    let rules: Set<CleanupRule>

    init(rules: Set<CleanupRule>) {
        self.rules = rules
    }

    /// The first enabled rule that matches `path`, if any.
    func match(_ path: String) -> CleanupRule? {
        CleanupRule.allCases.first { rules.contains($0) && $0.matches(path: path) }
    }
}

/// Path helpers shared by the rule engine and the scanner.
nonisolated enum PathComponents {
    /// Splits a ZIP entry path on both `/` and `\` (some Windows tools write backslashes).
    static func split(_ path: String) -> [String] {
        path.replacingOccurrences(of: "\\", with: "/")
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)
    }

    /// Whether extracting this entry naively could write outside the target folder:
    /// absolute paths, drive letters, or `..` components ("path traversal" / "zip slip").
    static func isUnsafe(_ path: String) -> Bool {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        if normalized.hasPrefix("/") || normalized.hasPrefix("~") {
            return true
        }
        if normalized.count >= 2, normalized.dropFirst().first == ":",
            normalized.first?.isLetter == true
        {
            return true
        }
        return split(normalized).contains("..")
    }
}
