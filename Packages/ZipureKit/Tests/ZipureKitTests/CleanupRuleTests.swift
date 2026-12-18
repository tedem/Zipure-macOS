//
//  CleanupRuleTests.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Testing

@testable import ZipureKit

/// Every rule, including the optional ones.
let allRules = Set(CleanupRule.allCases)

struct CleanupRuleTests {
    @Test(
        arguments: [
            ("__MACOSX/", CleanupRule.resourceForks),
            ("__MACOSX/Photos/._IMG_0001.jpg", .resourceForks),
            ("Project/._notes.txt", .resourceForks),
            (".DS_Store", .finderMetadata),
            ("Project/Assets/.DS_Store", .finderMetadata),
            ("Project/Icon\r", .finderMetadata),
            (".Spotlight-V100/Store-V2/store.db", .systemFolders),
            (".Trashes/", .systemFolders),
            ("Volume/.fseventsd/0000", .systemFolders),
            ("Photos/Thumbs.db", .windowsMetadata),
            ("Photos/THUMBS.DB", .windowsMetadata),
            ("desktop.ini", .windowsMetadata),
            ("$RECYCLE.BIN/S-1-5-21/file", .windowsMetadata),
            ("Windows\\Path\\Thumbs.db", .windowsMetadata),
        ]
    )
    func detectsJunk(path: String, expected: CleanupRule) {
        #expect(CleanupRuleEngine(rules: allRules).match(path) == expected)
    }

    @Test(
        arguments: [
            "README.md",
            "Project/",
            "Project/main.swift",
            "Project/.gitignore",
            "Project/.env",
            "._",
            "Project/DS_Store.txt",
            "Project/Icon.png",
            "MACOSX/file.txt",
            "Photos/Thumbs.db.bak",
        ]
    )
    func keepsRegularFiles(path: String) {
        #expect(CleanupRuleEngine(rules: allRules).match(path) == nil)
    }

    @Test func respectsDisabledRules() {
        let rules: Set<CleanupRule> = [.finderMetadata]
        #expect(CleanupRuleEngine(rules: rules).match("__MACOSX/._a") == nil)
        #expect(CleanupRuleEngine(rules: rules).match("a/.DS_Store") == .finderMetadata)
        #expect(CleanupRuleEngine(rules: []).match("a/.DS_Store") == nil)
    }

    /// Only metadata that can be identified with certainty is removed by default.
    @Test func defaultsCoverOnlyMacOSMetadata() {
        let engine = CleanupRuleEngine(rules: CleanupRule.defaultRules)
        #expect(engine.match("__MACOSX/a/._b") == .resourceForks)
        #expect(engine.match("a/._b") == .resourceForks)
        #expect(engine.match("a/.DS_Store") == .finderMetadata)
        #expect(engine.match(".Spotlight-V100/store.db") == nil)
        #expect(engine.match(".Trashes/") == nil)
        #expect(engine.match("Photos/Thumbs.db") == nil)
    }

    @Test func profilesSelectTheirRules() {
        let custom: Set<CleanupRule> = [.windowsMetadata]
        #expect(CleaningProfile.recommended.rules(custom: custom) == CleanupRule.defaultRules)
        #expect(CleaningProfile.thorough.rules(custom: custom) == Set(CleanupRule.allCases))
        #expect(CleaningProfile.custom.rules(custom: custom) == custom)
    }

    @Test(
        arguments: [
            ("../evil.txt", true),
            ("a/../../b.txt", true),
            ("/etc/passwd", true),
            ("\\server\\share.txt", true),
            ("C:\\Windows\\x.txt", true),
            ("~/x.txt", true),
            ("a/b/c.txt", false),
            ("a/..b/c.txt", false),
            ("Project/.env", false),
        ]
    )
    func detectsUnsafePaths(path: String, unsafe: Bool) {
        #expect(PathComponents.isUnsafe(path) == unsafe)
    }
}
