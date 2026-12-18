//
//  IntegrityValidator.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation
import zlib

/// Re-opens a freshly written archive and proves that it is intact.
///
/// 1. The archive is parsed again and must list exactly the kept entries, in order.
/// 2. Every stored or deflated entry is decompressed and checked against its CRC-32.
/// 3. Entries that cannot be decoded (encrypted, or unusual compression methods) are
///    compared byte for byte with the original instead.
///
/// Decompression is streamed and stops as soon as an entry produces more data than it
/// declares, so hostile "compression bombs" cannot exhaust memory or disk.
nonisolated enum IntegrityValidator {
    private static let localHeaderSize = 30
    private static let bufferSize = 256 << 10

    static func validate(
        output url: URL,
        plan: CleanupPlan,
        source: FileHandle,
        newPositions: [UInt64: UInt64],
        progress: ArchiveWriter.ProgressHandler? = nil
    ) throws -> VerificationSummary {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let layout = try ZipArchiveLayout.read(from: handle)
        guard layout.entries.count == plan.keptEntries.count,
            zip(layout.entries, plan.keptEntries).allSatisfy({ $0.path == $1.path })
        else {
            throw ZipureError.corruptArchive(reason: .verificationFailed)
        }

        let total = max(layout.entries.reduce(UInt64(0)) { $0 + $1.compressedSize }, 1)
        var processed: UInt64 = 0
        var summary = VerificationSummary()

        for (entry, original) in zip(layout.entries, plan.keptEntries) {
            try Task.checkCancellation()

            let header = try handle.readExactly(localHeaderSize, at: entry.localHeaderPosition)
            guard header.uint32(at: 0) == ZipSignature.localFileHeader else {
                throw ZipureError.corruptArchive(reason: .verificationFailed)
            }
            let dataStart =
                entry.localHeaderPosition + UInt64(localHeaderSize)
                + UInt64(header.uint16(at: 26)) + UInt64(header.uint16(at: 28))

            if entry.isDirectory, entry.compressedSize == 0 {
                continue
            }

            let decodable =
                !entry.isEncrypted && (entry.compressionMethod == 0 || entry.compressionMethod == 8)

            if decodable {
                let (crc, size) =
                    entry.compressionMethod == 0
                    ? try storedChecksum(handle, at: dataStart, count: entry.compressedSize)
                    : try inflatedChecksum(
                        handle,
                        at: dataStart,
                        compressedSize: entry.compressedSize,
                        expectedSize: entry.uncompressedSize
                    )
                guard crc == entry.crc32, size == entry.uncompressedSize else {
                    throw ZipureError.checksumMismatch(path: entry.path)
                }
                summary.checksumVerified += 1
            } else {
                guard let segment = plan.segment(startingAt: original.localHeaderPosition),
                    let newStart = newPositions[original.localHeaderPosition],
                    try sameBytes(
                        source,
                        at: segment.range.lowerBound,
                        handle,
                        at: newStart,
                        count: UInt64(segment.range.count)
                    )
                else {
                    throw ZipureError.checksumMismatch(path: entry.path)
                }
                summary.byteCompared += 1
            }

            processed += entry.compressedSize
            progress?(min(Double(processed) / Double(total), 1))
        }

        progress?(1)
        return summary
    }

    // MARK: - Checks

    private static func storedChecksum(
        _ handle: FileHandle,
        at offset: UInt64,
        count: UInt64
    ) throws -> (UInt32, UInt64) {
        try handle.seek(toOffset: offset)
        var crc = zlib.crc32(0, nil, 0)
        var remaining = count

        while remaining > 0 {
            try Task.checkCancellation()
            let length = Int(min(UInt64(bufferSize), remaining))
            guard let chunk = try handle.read(upToCount: length), chunk.count == length else {
                throw ZipureError.corruptArchive(reason: .unexpectedEndOfFile)
            }
            crc = chunk.withUnsafeBytes { bytes in
                zlib.crc32(crc, bytes.bindMemory(to: Bytef.self).baseAddress, uInt(bytes.count))
            }
            remaining -= UInt64(length)
        }

        return (UInt32(crc), count)
    }

    private static func inflatedChecksum(
        _ handle: FileHandle,
        at offset: UInt64,
        compressedSize: UInt64,
        expectedSize: UInt64
    ) throws -> (UInt32, UInt64) {
        var stream = z_stream()
        // Negative window bits: raw deflate data, as stored in ZIP files.
        guard
            inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
                == Z_OK
        else {
            throw ZipureError.corruptArchive(reason: .verificationFailed)
        }
        defer { inflateEnd(&stream) }

        try handle.seek(toOffset: offset)
        var crc = zlib.crc32(0, nil, 0)
        var produced: UInt64 = 0
        var remaining = compressedSize
        var outputBuffer = [Bytef](repeating: 0, count: bufferSize)
        var finished = false

        while !finished {
            try Task.checkCancellation()

            let length = Int(min(UInt64(bufferSize), remaining))
            let chunk = length > 0 ? (try handle.read(upToCount: length) ?? Data()) : Data()
            guard chunk.count == length else {
                throw ZipureError.corruptArchive(reason: .unexpectedEndOfFile)
            }
            remaining -= UInt64(length)
            var madeProgress = false

            try chunk.withUnsafeBytes { input in
                stream.next_in = UnsafeMutablePointer(
                    mutating: input.bindMemory(to: Bytef.self).baseAddress)
                stream.avail_in = uInt(input.count)

                repeat {
                    let (status, count) = outputBuffer.withUnsafeMutableBufferPointer { output in
                        stream.next_out = output.baseAddress
                        stream.avail_out = uInt(output.count)
                        let status = inflate(&stream, Z_NO_FLUSH)
                        let count = output.count - Int(stream.avail_out)
                        crc = zlib.crc32(crc, output.baseAddress, uInt(count))
                        return (status, count)
                    }

                    produced += UInt64(count)
                    madeProgress = madeProgress || count > 0
                    // An entry may never expand beyond what it declares.
                    guard produced <= expectedSize else {
                        throw ZipureError.corruptArchive(reason: .verificationFailed)
                    }

                    if status == Z_STREAM_END {
                        finished = true
                        return
                    }
                    guard status == Z_OK || status == Z_BUF_ERROR else {
                        throw ZipureError.corruptArchive(reason: .verificationFailed)
                    }
                } while stream.avail_in > 0 || stream.avail_out == 0
            }

            // All input consumed and no more output: the stream is truncated.
            if !finished, remaining == 0, length == 0, !madeProgress {
                throw ZipureError.corruptArchive(reason: .unexpectedEndOfFile)
            }
        }

        return (UInt32(crc), produced)
    }

    private static func sameBytes(
        _ lhs: FileHandle,
        at lhsOffset: UInt64,
        _ rhs: FileHandle,
        at rhsOffset: UInt64,
        count: UInt64
    ) throws -> Bool {
        var position: UInt64 = 0

        while position < count {
            try Task.checkCancellation()
            let length = Int(min(UInt64(bufferSize), count - position))
            try lhs.seek(toOffset: lhsOffset + position)
            try rhs.seek(toOffset: rhsOffset + position)
            guard let left = try lhs.read(upToCount: length),
                let right = try rhs.read(upToCount: length),
                left.count == length, left == right
            else {
                return false
            }
            position += UInt64(length)
        }

        return true
    }
}
