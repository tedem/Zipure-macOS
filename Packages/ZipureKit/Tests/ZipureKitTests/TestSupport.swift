//
//  TestSupport.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import CryptoKit
import Foundation
import Testing
import zlib

@testable import ZipureKit

/// A temporary directory that is removed when the test ends.
final class Sandbox {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "ZipureTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    func path(_ name: String) -> URL {
        url.appending(path: name)
    }

    @discardableResult
    func write(_ contents: String, to name: String) throws -> URL {
        let file = path(name)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(contents.utf8).write(to: file)
        return file
    }
}

/// Runs a command-line tool and returns its exit status and standard output.
@discardableResult
func run(_ tool: String, _ arguments: [String], in directory: URL? = nil) throws -> (
    status: Int32, output: String
) {
    let process = Process()
    process.executableURL = URL(filePath: tool)
    process.arguments = arguments
    process.currentDirectoryURL = directory

    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = Pipe()

    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()

    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
}

/// Lists entry names with Info-ZIP's `zipinfo`, an independent implementation.
func entryNames(of archive: URL) throws -> [String] {
    try run("/usr/bin/zipinfo", ["-1", archive.path]).output
        .split(separator: "\n")
        .map(String.init)
}

/// SHA-256 of a file, to prove it was not modified.
func sha256(of file: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
}

/// Extracts the archive with `ditto`, which uses the same engine as the Finder.
func finderCanExtract(_ archive: URL, into folder: URL) throws -> Bool {
    try run("/usr/bin/ditto", ["-x", "-k", archive.path, folder.path]).status == 0
}

/// Tests the archive with Info-ZIP's `unzip -t`.
func archiveIsValid(_ archive: URL) throws -> Bool {
    try run("/usr/bin/unzip", ["-tqq", archive.path]).status == 0
}

func extract(_ entry: String, from archive: URL) throws -> String {
    try run("/usr/bin/unzip", ["-p", archive.path, entry]).output
}

// MARK: - Hand-built archives

/// Builds ZIP archives byte by byte, to cover layouts that the system `zip` tool does not
/// produce on demand: full ZIP64 records, data descriptors, prepended data, comments,
/// legacy (CP437) names, hostile paths and entries that lie about their size.
struct TestZipBuilder {
    struct Entry {
        var name: Data
        var contents: Data
        /// 0 = stored, 8 = deflate.
        var method: UInt16 = 0
        var isUTF8 = true
        /// Overrides the uncompressed size written to the headers.
        var declaredSize: UInt64?
    }

    var entries: [Entry] = []
    var zip64 = false
    var dataDescriptors = false
    var comment = Data()
    var prefix = Data()
    /// Overrides the entry count written to the end records.
    var declaredEntryCount: UInt64?

    mutating func add(_ name: String, _ contents: String = "", method: UInt16 = 0) {
        entries.append(Entry(name: Data(name.utf8), contents: Data(contents.utf8), method: method))
    }

    mutating func add(_ entry: Entry) {
        entries.append(entry)
    }

    func build() -> Data {
        var body = Data()
        var directory = Data()
        let version: UInt16 = zip64 ? 45 : 20

        for entry in entries {
            let offset = UInt64(prefix.count + body.count)
            let name = entry.name
            let flags: UInt16 = (entry.isUTF8 ? 1 << 11 : 0) | (dataDescriptors ? 1 << 3 : 0)
            let data = entry.method == 8 ? rawDeflate(entry.contents) : entry.contents
            let size = entry.declaredSize ?? UInt64(entry.contents.count)
            let compressed = UInt64(data.count)
            let crc = crc32(entry.contents)

            // Local file header.
            var localExtra = Data()
            if zip64 {
                localExtra.appendLittleEndian(UInt16(1))
                localExtra.appendLittleEndian(UInt16(16))
                localExtra.appendLittleEndian(dataDescriptors ? 0 : size)
                localExtra.appendLittleEndian(dataDescriptors ? 0 : compressed)
            }

            body.appendLittleEndian(UInt32(0x0403_4b50))
            body.appendLittleEndian(version)
            body.appendLittleEndian(flags)
            body.appendLittleEndian(entry.method)
            body.appendLittleEndian(UInt16(0))  // Time.
            body.appendLittleEndian(UInt16(0x5A21))  // Date: 2025-01-01.
            body.appendLittleEndian(dataDescriptors ? 0 : crc)
            body.appendLittleEndian(
                zip64 ? UInt32.max : UInt32(dataDescriptors ? 0 : compressed))
            body.appendLittleEndian(zip64 ? UInt32.max : UInt32(dataDescriptors ? 0 : size))
            body.appendLittleEndian(UInt16(name.count))
            body.appendLittleEndian(UInt16(localExtra.count))
            body.append(name)
            body.append(localExtra)
            body.append(data)

            if dataDescriptors {
                body.appendLittleEndian(UInt32(0x0807_4b50))
                body.appendLittleEndian(crc)
                if zip64 {
                    body.appendLittleEndian(compressed)
                    body.appendLittleEndian(size)
                } else {
                    body.appendLittleEndian(UInt32(compressed))
                    body.appendLittleEndian(UInt32(size))
                }
            }

            // Central directory record.
            var centralExtra = Data()
            if zip64 {
                centralExtra.appendLittleEndian(UInt16(1))
                centralExtra.appendLittleEndian(UInt16(24))
                centralExtra.appendLittleEndian(size)
                centralExtra.appendLittleEndian(compressed)
                centralExtra.appendLittleEndian(offset - UInt64(prefix.count))
            }

            directory.appendLittleEndian(UInt32(0x0201_4b50))
            directory.appendLittleEndian(UInt16(0x031E))  // Unix, 3.0.
            directory.appendLittleEndian(version)
            directory.appendLittleEndian(flags)
            directory.appendLittleEndian(entry.method)
            directory.appendLittleEndian(UInt16(0))
            directory.appendLittleEndian(UInt16(0x5A21))
            directory.appendLittleEndian(crc)
            directory.appendLittleEndian(zip64 ? UInt32.max : UInt32(compressed))
            directory.appendLittleEndian(zip64 ? UInt32.max : UInt32(size))
            directory.appendLittleEndian(UInt16(name.count))
            directory.appendLittleEndian(UInt16(centralExtra.count))
            directory.appendLittleEndian(UInt16(0))
            directory.appendLittleEndian(UInt16(0))
            directory.appendLittleEndian(UInt16(0))
            directory.appendLittleEndian(UInt32(0o100644) << 16)
            directory.appendLittleEndian(
                zip64 ? UInt32.max : UInt32(offset - UInt64(prefix.count))
            )
            directory.append(name)
            directory.append(centralExtra)
        }

        let directoryOffset = UInt64(body.count)
        var archive = prefix
        archive.append(body)
        archive.append(directory)

        let count = declaredEntryCount ?? UInt64(entries.count)
        if zip64 {
            let recordOffset = directoryOffset + UInt64(directory.count)
            archive.appendLittleEndian(UInt32(0x0606_4b50))
            archive.appendLittleEndian(UInt64(44))
            archive.appendLittleEndian(UInt16(45))
            archive.appendLittleEndian(UInt16(45))
            archive.appendLittleEndian(UInt32(0))
            archive.appendLittleEndian(UInt32(0))
            archive.appendLittleEndian(count)
            archive.appendLittleEndian(count)
            archive.appendLittleEndian(UInt64(directory.count))
            archive.appendLittleEndian(directoryOffset)

            archive.appendLittleEndian(UInt32(0x0706_4b50))
            archive.appendLittleEndian(UInt32(0))
            archive.appendLittleEndian(recordOffset)
            archive.appendLittleEndian(UInt32(1))
        }

        archive.appendLittleEndian(UInt32(0x0605_4b50))
        archive.appendLittleEndian(UInt16(0))
        archive.appendLittleEndian(UInt16(0))
        archive.appendLittleEndian(zip64 ? UInt16.max : UInt16(truncatingIfNeeded: count))
        archive.appendLittleEndian(zip64 ? UInt16.max : UInt16(truncatingIfNeeded: count))
        archive.appendLittleEndian(zip64 ? UInt32.max : UInt32(directory.count))
        archive.appendLittleEndian(zip64 ? UInt32.max : UInt32(directoryOffset))
        archive.appendLittleEndian(UInt16(comment.count))
        archive.append(comment)

        return archive
    }

    private func crc32(_ data: Data) -> UInt32 {
        let value = data.withUnsafeBytes { bytes in
            zlib.crc32(0, bytes.bindMemory(to: Bytef.self).baseAddress, uInt(bytes.count))
        }
        return UInt32(value)
    }

    /// Raw deflate data, as stored inside ZIP files.
    private func rawDeflate(_ data: Data) -> Data {
        var stream = z_stream()
        deflateInit2_(
            &stream, Z_BEST_COMPRESSION, Z_DEFLATED, -MAX_WBITS, 8, Z_DEFAULT_STRATEGY,
            ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        defer { deflateEnd(&stream) }

        var output = [Bytef](
            repeating: 0, count: Int(deflateBound(&stream, uLong(data.count))) + 64)
        var input = [Bytef](data)
        let count = input.withUnsafeMutableBufferPointer { inBuffer in
            output.withUnsafeMutableBufferPointer { outBuffer in
                stream.next_in = inBuffer.baseAddress
                stream.avail_in = uInt(inBuffer.count)
                stream.next_out = outBuffer.baseAddress
                stream.avail_out = uInt(outBuffer.count)
                deflate(&stream, Z_FINISH)
                return outBuffer.count - Int(stream.avail_out)
            }
        }
        return Data(output.prefix(count))
    }
}
