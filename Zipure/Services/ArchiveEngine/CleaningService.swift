//
//  CleaningService.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Where a cleaned archive goes. The original archive is never modified, renamed, or moved.
nonisolated enum CleanDestination: Sendable, Equatable {
    /// Write to this exact file (chosen in a save panel), replacing it if it exists.
    case file(URL)
    /// Write into this folder as `<name><suffix>.zip`, never overwriting existing files.
    case folder(URL, suffix: String)

    static let defaultSuffix = "-cleaned"
}

/// Cleans one archive end to end and places the verified result at its destination.
///
/// - The free space is checked before anything is written.
/// - The archive is written to a temporary file, verified, and only then moved into place,
///   so a failure or cancellation never leaves a partial or unverified file behind.
nonisolated enum CleaningService {
    /// Reports the free space of the volume holding a URL. Replaceable in tests.
    typealias CapacityProvider = @Sendable (URL) -> UInt64?

    /// Extra room kept free on top of the archive's size.
    private static let spaceMargin: UInt64 = 1 << 20

    static func run(
        input: URL,
        destination: CleanDestination,
        rules: Set<CleanupRule>,
        progress: ArchiveCleaner.ProgressHandler? = nil,
        temporaryDirectory: URL? = nil,
        availableCapacity: CapacityProvider = CleaningService.availableCapacity(at:)
    ) throws -> CleanResult {
        let fileManager = FileManager.default
        let targetFolder: URL
        switch destination {
        case .file(let url):
            guard !isSameFile(url, input) else {
                throw ZipureError.sameInputAndOutput
            }
            targetFolder = url.deletingLastPathComponent()
        case .folder(let folder, _):
            targetFolder = folder
        }

        // 1. Check the free space before writing anything.
        let report = try ArchiveScanner.scan(input, rules: rules)
        let required = report.expectedOutputSize + spaceMargin
        let workFolder = temporaryDirectory ?? fileManager.temporaryDirectory
        for folder in Set([workFolder.standardizedFileURL, targetFolder.standardizedFileURL]) {
            if let available = availableCapacity(folder), available < required {
                throw ZipureError.insufficientDiskSpace(
                    required: required, available: available)
            }
        }

        // 2. Write and verify a temporary copy.
        let temporaryURL = workFolder.appending(path: "Zipure-\(UUID().uuidString).zip")
        defer { try? fileManager.removeItem(at: temporaryURL) }

        let result = try ArchiveCleaner.clean(
            input,
            to: temporaryURL,
            rules: rules,
            progress: progress
        )
        try Task.checkCancellation()

        // 3. Move the verified archive into place.
        let outputURL: URL
        switch destination {
        case .file(let url):
            // The user confirmed replacing this file in the save panel. Removing and then
            // moving (a rename on the same volume) also works inside the App Sandbox, where
            // only the chosen file, not its folder, is accessible.
            if fileManager.fileExists(atPath: url.path(percentEncoded: false)) {
                try fileManager.removeItem(at: url)
            }
            try fileManager.moveItem(at: temporaryURL, to: url)
            outputURL = url

        case .folder(let folder, let suffix):
            outputURL = uniqueURL(for: input, in: folder, suffix: suffix)
            try fileManager.moveItem(at: temporaryURL, to: outputURL)
        }

        return result.withOutputURL(outputURL)
    }

    /// The first free name of the form `name-cleaned.zip`, `name-cleaned 2.zip`, ...
    static func uniqueURL(for input: URL, in folder: URL, suffix: String) -> URL {
        let trimmed = suffix.trimmingCharacters(in: .whitespaces)
        let suffix = trimmed.isEmpty ? CleanDestination.defaultSuffix : trimmed
        let baseName = input.deletingPathExtension().lastPathComponent + suffix
        let pathExtension = input.pathExtension.isEmpty ? "zip" : input.pathExtension

        var candidate = folder.appending(path: "\(baseName).\(pathExtension)")
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path(percentEncoded: false))
            || isSameFile(candidate, input)
        {
            candidate = folder.appending(path: "\(baseName) \(counter).\(pathExtension)")
            counter += 1
        }
        return candidate
    }

    /// Free space for important data on the volume holding `url`.
    static func availableCapacity(at url: URL) -> UInt64? {
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]
        )
        return values?.volumeAvailableCapacityForImportantUsage.map { UInt64(max($0, 0)) }
    }

    private static func isSameFile(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.standardizedFileURL.resolvingSymlinksInPath()
            == rhs.standardizedFileURL.resolvingSymlinksInPath()
    }
}
