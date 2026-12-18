//
//  ArchiveScanner.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Reads an archive's structure and decides what cleaning would do, without changing it.
nonisolated enum ArchiveScanner {
    /// Lists every entry and marks the ones the rules would remove.
    static func scan(_ url: URL, rules: Set<CleanupRule>) throws -> ScanReport {
        let layout = try ZipArchiveLayout.read(from: url)
        return CleanupPlan(layout: layout, rules: rules).report
    }
}

/// Which byte ranges of the input survive cleaning, and where they come from.
nonisolated struct CleanupPlan: Sendable {
    /// A contiguous run of bytes holding one local header, its data and any data descriptor.
    struct Segment: Sendable {
        let range: Range<UInt64>
        var isKept: Bool
    }

    let layout: ZipArchiveLayout
    let keptEntries: [ZipEntryRecord]
    let segments: [Segment]
    /// Bytes before the first entry (usually empty, or a self-extractor stub).
    let prefix: Range<UInt64>
    let report: ScanReport

    init(layout: ZipArchiveLayout, rules: Set<CleanupRule>) {
        self.layout = layout
        let engine = CleanupRuleEngine(rules: rules)

        var kept: [ZipEntryRecord] = []
        var entries: [ArchiveEntry] = []
        var removedDirectoryBytes: UInt64 = 0
        entries.reserveCapacity(layout.entries.count)

        for record in layout.entries {
            let rule = engine.match(record.path)
            entries.append(
                ArchiveEntry(
                    id: record.index,
                    path: record.path,
                    compressedSize: record.compressedSize,
                    uncompressedSize: record.uncompressedSize,
                    isDirectory: record.isDirectory,
                    isEncrypted: record.isEncrypted,
                    compressionMethod: record.compressionMethod,
                    rule: rule,
                    hasUnsafePath: PathComponents.isUnsafe(record.path)
                )
            )

            if rule == nil {
                kept.append(record)
            } else {
                removedDirectoryBytes += UInt64(record.record.count)
            }
        }

        // Each entry's data runs from its local header up to the next local header (or the
        // central directory). Using the gaps between offsets captures data descriptors too.
        let starts = Set(layout.entries.map(\.localHeaderPosition)).sorted()
        let keptStarts = Set(kept.map(\.localHeaderPosition))
        var segments: [Segment] = []
        segments.reserveCapacity(starts.count)

        for (index, start) in starts.enumerated() {
            let end = index + 1 < starts.count ? starts[index + 1] : layout.centralDirectoryPosition
            segments.append(Segment(range: start..<end, isKept: keptStarts.contains(start)))
        }

        let removedDataBytes = segments.filter { !$0.isKept }
            .reduce(UInt64(0)) { $0 + UInt64($1.range.count) }

        self.keptEntries = kept
        self.segments = segments
        self.prefix = 0..<(starts.first ?? layout.centralDirectoryPosition)
        self.report = ScanReport(
            fileSize: layout.fileSize,
            entries: entries,
            removableBytes: removedDataBytes + removedDirectoryBytes
        )
    }

    /// The source segment that holds the entry starting at `position`.
    func segment(startingAt position: UInt64) -> Segment? {
        var low = 0
        var high = segments.count - 1
        while low <= high {
            let middle = (low + high) / 2
            let start = segments[middle].range.lowerBound
            if start == position { return segments[middle] }
            if start < position { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }
}
