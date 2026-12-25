//
//  ZipArchiveLayout.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Signatures and limits of the ZIP file format (PKWARE APPNOTE 6.3).
nonisolated enum ZipSignature {
    static let localFileHeader: UInt32 = 0x0403_4b50
    static let centralDirectoryHeader: UInt32 = 0x0201_4b50
    static let endOfCentralDirectory: UInt32 = 0x0605_4b50
    static let zip64EndOfCentralDirectory: UInt32 = 0x0606_4b50
    static let zip64EndOfCentralDirectoryLocator: UInt32 = 0x0706_4b50
    static let zip64ExtraFieldTag: UInt16 = 0x0001
}

/// Safety limits that protect against hostile or absurd archives.
nonisolated enum ArchiveLimits {
    /// More entries than this is treated as a hostile archive.
    static let maxEntryCount = 1_000_000
    /// The central directory is read into memory, so its size is capped.
    static let maxCentralDirectorySize: UInt64 = 512 << 20
}

/// One entry as recorded in the archive's central directory.
nonisolated struct ZipEntryRecord: Sendable {
    /// Where the local header offset is stored inside `record`.
    enum OffsetField: Sendable, Equatable {
        /// The classic 32-bit field at byte 42 of the record.
        case standard
        /// A 64-bit value inside the ZIP64 extra field, at the given byte position.
        case zip64(position: Int)
    }

    /// Position of the entry in the central directory.
    let index: Int
    /// Entry path, decoded from UTF-8 or CP437.
    let path: String
    /// The complete, unmodified central directory record.
    let record: Data
    /// Absolute position of the entry's local file header in the file.
    let localHeaderPosition: UInt64
    let compressedSize: UInt64
    let uncompressedSize: UInt64
    let offsetField: OffsetField
    /// General purpose bit flags.
    let flags: UInt16
    /// Compression method: 0 = stored, 8 = deflate, others are copied but not decoded.
    let compressionMethod: UInt16
    /// CRC-32 of the uncompressed data, as recorded in the central directory.
    let crc32: UInt32

    var isDirectory: Bool {
        path.hasSuffix("/") || path.hasSuffix("\\")
    }

    /// Bit 0: the entry's data is encrypted.
    var isEncrypted: Bool {
        flags & 1 != 0
    }
}

/// The structural layout of a ZIP archive: its entries and where everything lives.
///
/// Only the central directory is read into memory, so this works for archives of any size.
nonisolated struct ZipArchiveLayout: Sendable {
    private static let endRecordSize = 22
    private static let zip64LocatorSize = 20
    private static let zip64EndRecordSize = 56
    private static let centralHeaderSize = 46
    private static let maxCommentLength = 0xFFFF

    let fileSize: UInt64
    let entries: [ZipEntryRecord]
    /// Absolute position of the first central directory record.
    let centralDirectoryPosition: UInt64
    /// The archive comment stored in the end of central directory record.
    let comment: Data
    /// Whether the archive contains ZIP64 end records.
    let usesZip64: Bool
    /// Number of bytes stored before the archive's own offsets begin (for example, a
    /// self-extractor stub).
    ///
    /// Absolute position = stored offset + `offsetBias`.
    let offsetBias: UInt64

    /// Reads the layout of the archive at `url`.
    static func read(from url: URL) throws -> ZipArchiveLayout {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try read(from: handle)
    }

    /// Reads the layout of the archive behind `handle`.
    static func read(from handle: FileHandle) throws -> ZipArchiveLayout {
        let fileSize = try handle.seekToEnd()
        guard fileSize >= UInt64(endRecordSize) else {
            throw ZipureError.notAZipArchive
        }

        // 1. Locate the end of central directory record, searching backwards past the comment.
        let tailLength = Int(min(fileSize, UInt64(endRecordSize + maxCommentLength)))
        let tailStart = fileSize - UInt64(tailLength)
        let tail = try handle.readExactly(tailLength, at: tailStart)

        guard let endIndex = findEndRecord(in: tail) else {
            throw ZipureError.notAZipArchive
        }

        let endRecordPosition = tailStart + UInt64(endIndex)
        let diskNumber = tail.uint16(at: endIndex + 4)
        let centralDirectoryDisk = tail.uint16(at: endIndex + 6)
        let entriesOnDisk = tail.uint16(at: endIndex + 8)
        var totalEntries = UInt64(tail.uint16(at: endIndex + 10))
        var centralDirectorySize = UInt64(tail.uint32(at: endIndex + 12))
        var storedCentralDirectoryOffset = UInt64(tail.uint32(at: endIndex + 16))
        let commentLength = Int(tail.uint16(at: endIndex + 20))
        let commentStart = endIndex + endRecordSize
        let commentEnd = min(commentStart + commentLength, tail.count)
        let comment = Data(tail[commentStart..<commentEnd])

        // 2. Look for ZIP64 end records just before it.
        var usesZip64 = false
        var centralDirectoryEnd = endRecordPosition

        if let zip64 = try readZip64EndRecord(handle: handle, endRecordPosition: endRecordPosition)
        {
            usesZip64 = true
            centralDirectoryEnd = zip64.position
            totalEntries = zip64.totalEntries
            centralDirectorySize = zip64.centralDirectorySize
            storedCentralDirectoryOffset = zip64.centralDirectoryOffset

            guard zip64.diskNumber == 0, zip64.centralDirectoryDisk == 0,
                zip64.entriesOnDisk == zip64.totalEntries
            else {
                throw ZipureError.multiVolumeArchive
            }
        } else {
            guard diskNumber == 0, centralDirectoryDisk == 0,
                UInt64(entriesOnDisk) == totalEntries
            else {
                throw ZipureError.multiVolumeArchive
            }
        }

        // 3. Work out where the central directory really is. If data was prepended to
        //    the archive, every stored offset is off by the same amount.
        guard centralDirectorySize <= centralDirectoryEnd else {
            throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
        }
        guard centralDirectorySize <= ArchiveLimits.maxCentralDirectorySize,
            totalEntries <= UInt64(ArchiveLimits.maxEntryCount)
        else {
            throw ZipureError.tooManyEntries
        }

        let centralDirectoryPosition = centralDirectoryEnd - centralDirectorySize
        guard centralDirectoryPosition >= storedCentralDirectoryOffset else {
            throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
        }
        let offsetBias = centralDirectoryPosition - storedCentralDirectoryOffset

        // 4. Parse every central directory record.
        let directory = try handle.readExactly(
            Int(centralDirectorySize),
            at: centralDirectoryPosition
        )
        let entries = try parseCentralDirectory(
            directory,
            offsetBias: offsetBias,
            centralDirectoryPosition: centralDirectoryPosition
        )

        // Some writers store the entry count modulo 65,536 instead of using ZIP64.
        let countMatches =
            UInt64(entries.count) == totalEntries
            || (!usesZip64 && UInt64(entries.count) % 0x1_0000 == totalEntries)
        guard countMatches else {
            throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
        }

        return ZipArchiveLayout(
            fileSize: fileSize,
            entries: entries,
            centralDirectoryPosition: centralDirectoryPosition,
            comment: comment,
            usesZip64: usesZip64,
            offsetBias: offsetBias
        )
    }

    // MARK: - End records

    private static func findEndRecord(in tail: Data) -> Int? {
        var candidate: Int?
        var index = tail.count - endRecordSize

        while index >= 0 {
            if tail.uint32(at: index) == ZipSignature.endOfCentralDirectory {
                let commentLength = Int(tail.uint16(at: index + 20))
                let recordEnd = index + endRecordSize + commentLength

                // A record whose comment ends exactly at the end of the file is a
                // perfect match. Otherwise keep the last plausible one as a fallback.
                if recordEnd == tail.count {
                    return index
                }
                if recordEnd < tail.count, candidate == nil {
                    candidate = index
                }
            }
            index -= 1
        }

        return candidate
    }

    private struct Zip64EndRecord {
        let position: UInt64
        let diskNumber: UInt32
        let centralDirectoryDisk: UInt32
        let entriesOnDisk: UInt64
        let totalEntries: UInt64
        let centralDirectorySize: UInt64
        let centralDirectoryOffset: UInt64
    }

    private static func readZip64EndRecord(
        handle: FileHandle,
        endRecordPosition: UInt64
    ) throws -> Zip64EndRecord? {
        guard endRecordPosition >= UInt64(zip64LocatorSize) else {
            return nil
        }

        let locatorPosition = endRecordPosition - UInt64(zip64LocatorSize)
        let locator = try handle.readExactly(zip64LocatorSize, at: locatorPosition)
        guard locator.uint32(at: 0) == ZipSignature.zip64EndOfCentralDirectoryLocator else {
            return nil
        }

        guard locator.uint32(at: 16) <= 1 else {
            throw ZipureError.multiVolumeArchive
        }

        // The stored offset may be shifted by prepended data. The record normally sits
        // directly before the locator, so try the stored offset first, then search there.
        let storedPosition = locator.uint64(at: 8)
        var candidates = [storedPosition]
        if locatorPosition >= UInt64(zip64EndRecordSize) {
            candidates.append(locatorPosition - UInt64(zip64EndRecordSize))
        }

        for position in candidates where position + UInt64(zip64EndRecordSize) <= locatorPosition {
            let record = try handle.readExactly(zip64EndRecordSize, at: position)
            guard record.uint32(at: 0) == ZipSignature.zip64EndOfCentralDirectory else {
                continue
            }

            return Zip64EndRecord(
                position: position,
                diskNumber: record.uint32(at: 16),
                centralDirectoryDisk: record.uint32(at: 20),
                entriesOnDisk: record.uint64(at: 24),
                totalEntries: record.uint64(at: 32),
                centralDirectorySize: record.uint64(at: 40),
                centralDirectoryOffset: record.uint64(at: 48)
            )
        }

        throw ZipureError.corruptArchive(reason: .invalidZip64Record)
    }

    // MARK: - Central directory

    private static func parseCentralDirectory(
        _ directory: Data,
        offsetBias: UInt64,
        centralDirectoryPosition: UInt64
    ) throws -> [ZipEntryRecord] {
        var entries: [ZipEntryRecord] = []
        var cursor = 0

        while cursor < directory.count {
            guard directory.count - cursor >= centralHeaderSize,
                directory.uint32(at: cursor) == ZipSignature.centralDirectoryHeader
            else {
                throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
            }

            guard entries.count < ArchiveLimits.maxEntryCount else {
                throw ZipureError.tooManyEntries
            }

            let flags = directory.uint16(at: cursor + 8)
            let method = directory.uint16(at: cursor + 10)
            let crc = directory.uint32(at: cursor + 16)
            let compressedSize32 = directory.uint32(at: cursor + 20)
            let uncompressedSize32 = directory.uint32(at: cursor + 24)
            let nameLength = Int(directory.uint16(at: cursor + 28))
            let extraLength = Int(directory.uint16(at: cursor + 30))
            let commentLength = Int(directory.uint16(at: cursor + 32))
            let diskStart = directory.uint16(at: cursor + 34)
            let offset32 = directory.uint32(at: cursor + 42)

            let recordLength = centralHeaderSize + nameLength + extraLength + commentLength
            guard directory.count - cursor >= recordLength else {
                throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
            }

            let record = Data(directory[cursor..<(cursor + recordLength)])
            let nameData = record[centralHeaderSize..<(centralHeaderSize + nameLength)]
            let extraStart = centralHeaderSize + nameLength

            var compressedSize = UInt64(compressedSize32)
            var uncompressedSize = UInt64(uncompressedSize32)
            var storedOffset = UInt64(offset32)
            var offsetField = ZipEntryRecord.OffsetField.standard

            let needsZip64 =
                compressedSize32 == .max || uncompressedSize32 == .max || offset32 == .max
                || diskStart == .max
            if needsZip64 {
                let zip64 = try parseZip64ExtraField(
                    in: record,
                    range: extraStart..<(extraStart + extraLength),
                    hasUncompressedSize: uncompressedSize32 == .max,
                    hasCompressedSize: compressedSize32 == .max,
                    hasOffset: offset32 == .max
                )
                uncompressedSize = zip64.uncompressedSize ?? uncompressedSize
                compressedSize = zip64.compressedSize ?? compressedSize
                if let offset = zip64.offset {
                    storedOffset = offset.value
                    offsetField = .zip64(position: offset.position)
                }
            }

            let (localHeaderPosition, overflow) = storedOffset.addingReportingOverflow(offsetBias)
            guard !overflow, localHeaderPosition < centralDirectoryPosition else {
                throw ZipureError.corruptArchive(reason: .invalidCentralDirectory)
            }

            entries.append(
                ZipEntryRecord(
                    index: entries.count,
                    path: decodePath(Data(nameData), isUTF8: flags & (1 << 11) != 0),
                    record: record,
                    localHeaderPosition: localHeaderPosition,
                    compressedSize: compressedSize,
                    uncompressedSize: uncompressedSize,
                    offsetField: offsetField,
                    flags: flags,
                    compressionMethod: method,
                    crc32: crc
                )
            )

            cursor += recordLength
        }

        return entries
    }

    private struct Zip64ExtraField {
        var uncompressedSize: UInt64?
        var compressedSize: UInt64?
        var offset: (value: UInt64, position: Int)?
    }

    private static func parseZip64ExtraField(
        in record: Data,
        range: Range<Int>,
        hasUncompressedSize: Bool,
        hasCompressedSize: Bool,
        hasOffset: Bool
    ) throws -> Zip64ExtraField {
        var cursor = range.lowerBound

        while range.upperBound - cursor >= 4 {
            let tag = record.uint16(at: cursor)
            let size = Int(record.uint16(at: cursor + 2))
            let dataStart = cursor + 4
            let dataEnd = dataStart + size
            guard dataEnd <= range.upperBound else {
                break
            }

            if tag == ZipSignature.zip64ExtraFieldTag {
                var result = Zip64ExtraField()
                var position = dataStart

                // Fields appear in this fixed order, and only when the header value overflowed.
                if hasUncompressedSize {
                    guard position + 8 <= dataEnd else { break }
                    result.uncompressedSize = record.uint64(at: position)
                    position += 8
                }
                if hasCompressedSize {
                    guard position + 8 <= dataEnd else { break }
                    result.compressedSize = record.uint64(at: position)
                    position += 8
                }
                if hasOffset {
                    guard position + 8 <= dataEnd else { break }
                    result.offset = (record.uint64(at: position), position)
                }
                return result
            }

            cursor = dataEnd
        }

        throw ZipureError.corruptArchive(reason: .invalidZip64Record)
    }

    // MARK: - Names

    private static func decodePath(_ data: Data, isUTF8: Bool) -> String {
        if let string = String(data: data, encoding: .utf8) {
            return string
        }

        // Legacy archives store names in IBM code page 437.
        if !isUTF8 {
            let encoding = String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.dosLatinUS.rawValue)
                )
            )
            if let string = String(data: data, encoding: encoding) {
                return string
            }
        }

        return String(decoding: data, as: UTF8.self)
    }
}
