//
//  ZipureError.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// Errors produced while reading, cleaning or verifying an archive.
///
/// `errorDescription` is a plain-language message for the user; `technicalDetails` carries
/// the precise cause for the optional details view. Neither contains file contents.
nonisolated enum ZipureError: Error, Equatable, Sendable {
    enum CorruptionReason: String, Equatable, Sendable {
        case missingEndOfCentralDirectory
        case invalidCentralDirectory
        case invalidLocalHeader
        case invalidZip64Record
        case unexpectedEndOfFile
        case verificationFailed
    }

    /// The file does not look like a ZIP archive at all.
    case notAZipArchive
    /// The archive is damaged or truncated.
    case corruptArchive(reason: CorruptionReason)
    /// An entry's data does not match its recorded CRC-32 checksum.
    case checksumMismatch(path: String)
    /// Split or spanned archives (`.z01`, `.z02`, …) are not supported.
    case multiVolumeArchive
    /// The archive has more entries than Zipure is willing to process.
    case tooManyEntries
    /// There is not enough free space to write the cleaned archive.
    case insufficientDiskSpace(required: UInt64, available: UInt64)
    /// Input and output point to the same file; the original is never overwritten.
    case sameInputAndOutput
}

nonisolated extension ZipureError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .notAZipArchive:
            String(localized: "This file is not a ZIP archive.")
        case .corruptArchive:
            String(localized: "The archive is damaged or incomplete. The original was not changed.")
        case .checksumMismatch:
            String(
                localized:
                    "A file in the archive is damaged, so the cleaned copy could not be verified. The original was not changed."
            )
        case .multiVolumeArchive:
            String(localized: "Split (multi-part) archives are not supported.")
        case .tooManyEntries:
            String(localized: "The archive contains too many files to be processed safely.")
        case .insufficientDiskSpace(let required, _):
            String(
                localized:
                    "There is not enough free disk space. About \(Int64(clamping: required).formatted(.byteCount(style: .file))) is needed."
            )
        case .sameInputAndOutput:
            String(localized: "The original archive is never overwritten. Choose a different name.")
        }
    }

    /// Precise, non-localized cause, shown only when the user asks for details.
    var technicalDetails: String {
        switch self {
        case .notAZipArchive:
            "No end of central directory record was found."
        case .corruptArchive(let reason):
            "Corrupt archive: \(reason.rawValue)."
        case .checksumMismatch(let path):
            "CRC-32 mismatch in entry “\(path)”."
        case .multiVolumeArchive:
            "The archive spans several disks or volumes."
        case .tooManyEntries:
            "More than \(ArchiveLimits.maxEntryCount) entries or a central directory over \(ArchiveLimits.maxCentralDirectorySize) bytes."
        case .insufficientDiskSpace(let required, let available):
            "Required \(required) bytes, available \(available) bytes."
        case .sameInputAndOutput:
            "The output path resolves to the input file."
        }
    }
}
