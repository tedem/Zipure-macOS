//
//  ArchiveWriter.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Writes a new archive that contains only the kept entries of a `CleanupPlan`.
///
/// Entries are copied byte for byte, never decompressed or recompressed. This keeps the
/// process fast and preserves compression, timestamps, permissions, comments and encryption.
nonisolated struct ArchiveWriter {
    /// Progress is reported as a fraction between 0 and 1.
    typealias ProgressHandler = @Sendable (Double) -> Void

    static let chunkSize = 1 << 20

    struct Output {
        /// Size of the written archive.
        let byteCount: UInt64
        /// Where each kept segment starts in the output, keyed by its start in the input.
        let newPositions: [UInt64: UInt64]
    }

    private let input: FileHandle
    private let output: FileHandle
    private let plan: CleanupPlan
    private let progress: ProgressHandler?

    private var bytesWritten: UInt64 = 0
    private var lastReportedProgress = -1.0

    private init(
        input: FileHandle,
        output: FileHandle,
        plan: CleanupPlan,
        progress: ProgressHandler?
    ) {
        self.input = input
        self.output = output
        self.plan = plan
        self.progress = progress
    }

    /// Writes the cleaned archive described by `plan` from `input` to `output`.
    static func write(
        _ plan: CleanupPlan,
        from input: FileHandle,
        to output: FileHandle,
        progress: ProgressHandler? = nil
    ) throws -> Output {
        var writer = ArchiveWriter(input: input, output: output, plan: plan, progress: progress)
        let positions = try writer.write()
        try output.synchronize()
        return Output(byteCount: writer.bytesWritten, newPositions: positions)
    }

    private var totalBytesToCopy: UInt64 {
        UInt64(plan.prefix.count)
            + plan.segments.filter(\.isKept).reduce(0) { $0 + UInt64($1.range.count) }
    }

    private mutating func write() throws -> [UInt64: UInt64] {
        let layout = plan.layout
        let total = max(totalBytesToCopy, 1)
        var newPositions: [UInt64: UInt64] = [:]

        report(0)

        // 1. Anything stored before the first entry is kept as-is.
        try copy(plan.prefix, total: total)

        // 2. Local headers and data of every kept entry.
        for segment in plan.segments where segment.isKept {
            let header = try input.readExactly(4, at: segment.range.lowerBound)
            guard header.uint32(at: 0) == ZipSignature.localFileHeader else {
                throw ZipureError.corruptArchive(reason: .invalidLocalHeader)
            }

            newPositions[segment.range.lowerBound] = bytesWritten
            try copy(segment.range, total: total)
        }

        // 3. The central directory, with offsets updated to the new positions.
        let centralDirectoryStart = bytesWritten
        var directory = Data()

        for entry in plan.keptEntries {
            guard let newPosition = newPositions[entry.localHeaderPosition] else {
                throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
            }

            // Offsets only ever shrink, so a value that fitted before still fits.
            let storedOffset = newPosition - layout.offsetBias
            var record = entry.record
            switch entry.offsetField {
            case .standard:
                record.setLittleEndian(UInt32(storedOffset), at: 42)
            case .zip64(let position):
                record.setLittleEndian(storedOffset, at: position)
            }
            directory.append(record)
        }

        try output.write(contentsOf: directory)
        bytesWritten += UInt64(directory.count)

        // 4. End records.
        let trailer = makeEndRecords(
            entryCount: UInt64(plan.keptEntries.count),
            directorySize: UInt64(directory.count),
            directoryOffset: centralDirectoryStart - layout.offsetBias,
            zip64RecordOffset: bytesWritten - layout.offsetBias
        )
        try output.write(contentsOf: trailer)
        bytesWritten += UInt64(trailer.count)

        report(1)
        return newPositions
    }

    private mutating func copy(_ range: Range<UInt64>, total: UInt64) throws {
        guard !range.isEmpty else { return }

        try input.seek(toOffset: range.lowerBound)
        var remaining = range.upperBound - range.lowerBound

        while remaining > 0 {
            try Task.checkCancellation()

            let count = Int(min(UInt64(Self.chunkSize), remaining))
            guard let chunk = try input.read(upToCount: count), chunk.count == count else {
                throw ZipureError.corruptArchive(reason: .unexpectedEndOfFile)
            }
            try output.write(contentsOf: chunk)
            remaining -= UInt64(count)
            bytesWritten += UInt64(count)
            report(min(Double(bytesWritten) / Double(total), 0.99))
        }
    }

    private mutating func report(_ fraction: Double) {
        // Throttle to roughly one update per percent.
        guard let progress, fraction - lastReportedProgress >= 0.01 || fraction >= 1 else {
            return
        }
        lastReportedProgress = fraction
        progress(fraction)
    }

    private func makeEndRecords(
        entryCount: UInt64,
        directorySize: UInt64,
        directoryOffset: UInt64,
        zip64RecordOffset: UInt64
    ) -> Data {
        let layout = plan.layout
        let needsZip64 =
            layout.usesZip64 || entryCount >= 0xFFFF || directorySize >= 0xFFFF_FFFF
            || directoryOffset >= 0xFFFF_FFFF
        var data = Data()

        if needsZip64 {
            // ZIP64 end of central directory record.
            data.appendLittleEndian(ZipSignature.zip64EndOfCentralDirectory)
            data.appendLittleEndian(UInt64(44))  // Size of the remaining record.
            data.appendLittleEndian(UInt16(45))  // Version made by: 4.5.
            data.appendLittleEndian(UInt16(45))  // Version needed to extract: 4.5.
            data.appendLittleEndian(UInt32(0))  // This disk.
            data.appendLittleEndian(UInt32(0))  // Disk with the central directory.
            data.appendLittleEndian(entryCount)
            data.appendLittleEndian(entryCount)
            data.appendLittleEndian(directorySize)
            data.appendLittleEndian(directoryOffset)

            // ZIP64 end of central directory locator.
            data.appendLittleEndian(ZipSignature.zip64EndOfCentralDirectoryLocator)
            data.appendLittleEndian(UInt32(0))
            data.appendLittleEndian(zip64RecordOffset)
            data.appendLittleEndian(UInt32(1))
        }

        // Classic end of central directory record.
        data.appendLittleEndian(ZipSignature.endOfCentralDirectory)
        data.appendLittleEndian(UInt16(0))
        data.appendLittleEndian(UInt16(0))
        // Values that do not fit are saturated, which tells readers to use the ZIP64 record.
        data.appendLittleEndian(UInt16(clamping: entryCount))
        data.appendLittleEndian(UInt16(clamping: entryCount))
        data.appendLittleEndian(UInt32(clamping: directorySize))
        data.appendLittleEndian(UInt32(clamping: directoryOffset))
        data.appendLittleEndian(UInt16(layout.comment.count))
        data.append(layout.comment)

        return data
    }
}
