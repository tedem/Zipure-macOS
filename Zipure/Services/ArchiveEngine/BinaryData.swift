//
//  BinaryData.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Little-endian helpers for reading and writing ZIP structures.
///
/// All `Data` values handled here are expected to start at index zero;
/// callers create fresh copies with `Data(_:)` before using these helpers.
nonisolated extension Data {
    func uint16(at offset: Int) -> UInt16 {
        UInt16(self[offset]) | UInt16(self[offset + 1]) << 8
    }

    func uint32(at offset: Int) -> UInt32 {
        UInt32(uint16(at: offset)) | UInt32(uint16(at: offset + 2)) << 16
    }

    func uint64(at offset: Int) -> UInt64 {
        UInt64(uint32(at: offset)) | UInt64(uint32(at: offset + 4)) << 32
    }

    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }

    mutating func setLittleEndian<T: FixedWidthInteger>(_ value: T, at offset: Int) {
        Swift.withUnsafeBytes(of: value.littleEndian) { bytes in
            replaceSubrange(offset..<(offset + bytes.count), with: bytes)
        }
    }
}

nonisolated extension FileHandle {
    /// Reads exactly `count` bytes starting at `offset`, or throws if the file is too short.
    func readExactly(_ count: Int, at offset: UInt64) throws -> Data {
        try seek(toOffset: offset)
        let data = try read(upToCount: count) ?? Data()
        guard data.count == count else {
            throw ZipureError.corruptArchive(reason: .unexpectedEndOfFile)
        }
        return Data(data)
    }
}
