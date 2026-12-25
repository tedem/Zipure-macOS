//
//  ArchiveModels.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// One file or folder inside an archive, as shown in the preview.
nonisolated struct ArchiveEntry: Identifiable, Hashable, Sendable {
    /// Index of the entry in the central directory.
    let id: Int
    let path: String
    let compressedSize: UInt64
    let uncompressedSize: UInt64
    let isDirectory: Bool
    let isEncrypted: Bool
    let compressionMethod: UInt16
    /// The rule that removes this entry, or `nil` if it is kept.
    let rule: CleanupRule?
    /// The path could escape the target folder if the archive were extracted naively.
    let hasUnsafePath: Bool

    var willBeRemoved: Bool { rule != nil }

    /// The last path component, for example, `photo.jpg` for `Album/photo.jpg`.
    var name: String {
        PathComponents.split(path).last ?? path
    }

    /// Whether the integrity check can decode this entry and test its CRC-32.
    /// Other entries (encrypted, or unusual compression) are compared byte for byte instead.
    var isDecodable: Bool {
        !isEncrypted && (compressionMethod == 0 || compressionMethod == 8)
    }
}

/// What a scan found in an archive: every entry, and which ones will be removed.
nonisolated struct ScanReport: Sendable {
    let fileSize: UInt64
    let entries: [ArchiveEntry]
    let junkEntries: [ArchiveEntry]
    /// Exact number of bytes cleaning will remove from the file.
    let removableBytes: UInt64

    init(fileSize: UInt64, entries: [ArchiveEntry], removableBytes: UInt64) {
        self.fileSize = fileSize
        self.entries = entries
        self.junkEntries = entries.filter(\.willBeRemoved)
        self.removableBytes = removableBytes
    }

    var entryCount: Int { entries.count }
    var keptEntryCount: Int { entries.count - junkEntries.count }
    var isClean: Bool { junkEntries.isEmpty }

    /// Size of the cleaned archive.
    var expectedOutputSize: UInt64 { fileSize - min(removableBytes, fileSize) }

    var fileCount: Int { entries.count { !$0.isDirectory } }
    var totalUncompressedSize: UInt64 { entries.reduce(0) { $0 + $1.uncompressedSize } }
    var encryptedEntryCount: Int { entries.count(where: \.isEncrypted) }
    var unsafePathCount: Int { entries.count(where: \.hasUnsafePath) }

    func junkCount(for rule: CleanupRule) -> Int {
        junkEntries.count { $0.rule == rule }
    }
}

/// How the cleaned archive was verified.
nonisolated struct VerificationSummary: Sendable, Equatable {
    /// Entries decoded and checked against their CRC-32.
    var checksumVerified = 0
    /// Entries that can't be decoded (encrypted, unusual compression), compared byte for
    /// byte with the original instead.
    var byteCompared = 0
}

/// The outcome of cleaning one archive.
nonisolated struct CleanResult: Sendable {
    let outputURL: URL
    let originalSize: UInt64
    let cleanedSize: UInt64
    let removedEntries: [ArchiveEntry]
    let keptEntryCount: Int
    let verification: VerificationSummary

    var savedBytes: UInt64 { originalSize - min(cleanedSize, originalSize) }

    func withOutputURL(_ url: URL) -> CleanResult {
        CleanResult(
            outputURL: url,
            originalSize: originalSize,
            cleanedSize: cleanedSize,
            removedEntries: removedEntries,
            keptEntryCount: keptEntryCount,
            verification: verification
        )
    }
}
