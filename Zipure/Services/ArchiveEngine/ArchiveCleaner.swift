//
//  ArchiveCleaner.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Scans and cleans archives: plan with `ArchiveScanner`, write with `ArchiveWriter`, prove
/// the result with `IntegrityValidator`. A result is only returned once it is verified.
nonisolated enum ArchiveCleaner {
    typealias ProgressHandler = ArchiveWriter.ProgressHandler

    /// Share of the progress bar used by writing; the rest is verification.
    private static let writeShare = 0.6

    /// Inspects an archive without modifying it.
    static func scan(_ url: URL, rules: Set<CleanupRule>) throws -> ScanReport {
        try ArchiveScanner.scan(url, rules: rules)
    }

    /// Writes a cleaned, verified copy of `inputURL` to `outputURL`. The input is only read.
    @discardableResult
    static func clean(
        _ inputURL: URL,
        to outputURL: URL,
        rules: Set<CleanupRule>,
        progress: ProgressHandler? = nil
    ) throws -> CleanResult {
        guard
            inputURL.standardizedFileURL.resolvingSymlinksInPath()
                != outputURL.standardizedFileURL.resolvingSymlinksInPath()
        else {
            throw ZipureError.sameInputAndOutput
        }

        let input = try FileHandle(forReadingFrom: inputURL)
        defer { try? input.close() }

        let layout = try ZipArchiveLayout.read(from: input)
        let plan = CleanupPlan(layout: layout, rules: rules)

        guard
            FileManager.default.createFile(
                atPath: outputURL.path(percentEncoded: false), contents: nil)
        else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: outputURL])
        }

        let written: ArchiveWriter.Output
        do {
            let output = try FileHandle(forWritingTo: outputURL)
            defer { try? output.close() }
            written = try ArchiveWriter.write(plan, from: input, to: output) { fraction in
                progress?(fraction * writeShare)
            }
        }

        let verification = try IntegrityValidator.validate(
            output: outputURL,
            plan: plan,
            source: input,
            newPositions: written.newPositions
        ) { fraction in
            progress?(writeShare + fraction * (1 - writeShare))
        }

        return CleanResult(
            outputURL: outputURL,
            originalSize: layout.fileSize,
            cleanedSize: written.byteCount,
            removedEntries: plan.report.junkEntries,
            keptEntryCount: plan.keptEntries.count,
            verification: verification
        )
    }
}
