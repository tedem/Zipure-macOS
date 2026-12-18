//
//  Preferences.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Keys for settings stored in `UserDefaults`.
enum PreferenceKey {
    static let profile = "cleaningProfile"
    static let customRules = "enabledRules"
    static let outputLocation = "outputLocation"
    static let outputFolderBookmark = "outputFolderBookmark"
    static let outputSuffix = "outputSuffix"
    static let confirmBeforeCleaning = "confirmBeforeCleaning"
    static let showResults = "showResults"
    static let revealAfterCleaning = "revealAfterCleaning"

    /// Settings from earlier versions that are no longer used.
    static let retired = ["outputMode", "folderBookmarks"]
}

/// Where cleaned archives are saved. The original archive is never changed.
enum OutputLocation: String, CaseIterable, Identifiable {
    /// Ask with a save panel (one archive) or a folder panel (several).
    case askEachTime
    /// Save into a folder chosen once in Settings.
    case chosenFolder

    var id: String { rawValue }
}

enum PreferenceDefaults {
    static let profile = CleaningProfile.recommended
    static let outputLocation = OutputLocation.askEachTime
    static let outputSuffix = CleanDestination.defaultSuffix
    static let confirmBeforeCleaning = false
    static let showResults = true
    static let revealAfterCleaning = false
}

/// A set of cleanup rules, storable with `@AppStorage`.
struct RuleSelection: RawRepresentable, Equatable {
    var rules: Set<CleanupRule>

    init(rules: Set<CleanupRule> = CleanupRule.defaultRules) {
        self.rules = rules
    }

    init?(rawValue: String) {
        rules = Set(rawValue.split(separator: ",").compactMap { CleanupRule(rawValue: String($0)) })
    }

    var rawValue: String {
        CleanupRule.allCases.filter(rules.contains).map(\.rawValue).joined(separator: ",")
    }
}
