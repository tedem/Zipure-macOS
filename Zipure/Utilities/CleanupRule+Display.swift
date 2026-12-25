//
//  CleanupRule+Display.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

extension CleanupRule {
    var title: LocalizedStringResource {
        switch self {
        case .resourceForks: "Resource forks"
        case .finderMetadata: "Finder metadata"
        case .systemFolders: "System folders"
        case .windowsMetadata: "Windows metadata"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .resourceForks: "__MACOSX folders and ._ files created when compressing on a Mac."
        case .finderMetadata: ".DS_Store files and custom folder icons."
        case .systemFolders:
            "Optional. .Spotlight-V100, .Trashes, .fseventsd, and similar folders copied from a disk. Usually junk, but check the preview first."
        case .windowsMetadata:
            "Optional. Thumbs.db, desktop.ini, and $RECYCLE.BIN from Windows. Some apps rely on desktop.ini."
        }
    }

    var symbolName: String {
        switch self {
        case .resourceForks: "applelogo"
        case .finderMetadata: "folder.badge.gearshape"
        case .systemFolders: "externaldrive"
        case .windowsMetadata: "pc"
        }
    }
}

extension CleaningProfile {
    var title: LocalizedStringResource {
        switch self {
        case .recommended: "Recommended"
        case .thorough: "Thorough"
        case .custom: "Custom"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .recommended: "Removes only macOS metadata: __MACOSX, ._ files, and .DS_Store."
        case .thorough: "Also removes Windows files and system folders copied from disks."
        case .custom: "Uses the categories you turn on below."
        }
    }

    var symbolName: String {
        switch self {
        case .recommended: "checkmark.shield"
        case .thorough: "sparkles"
        case .custom: "slider.horizontal.3"
        }
    }
}

extension UInt64 {
    /// File-size formatting, for example, "1.2 MB".
    var formattedByteCount: String {
        Int64(clamping: self).formatted(.byteCount(style: .file))
    }
}
