//
//  ArchiveItem.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation
import Observation

/// A failure shown to the user: a plain message, plus technical details on request.
struct ItemFailure: Hashable, Sendable {
    let message: String
    let details: String?

    init(_ error: any Error) {
        message = error.localizedDescription
        if let error = error as? ZipureError {
            details = error.technicalDetails
        } else {
            let nsError = error as NSError
            details = "\(nsError.domain) \(nsError.code)"
        }
    }
}

/// One archive in the queue, and where it is in the scan → clean lifecycle.
@Observable
final class ArchiveItem: Identifiable {
    enum Phase {
        case scanning
        case ready(ScanReport)
        case cleaning(ScanReport, progress: Double)
        case cleaned(CleanResult)
        case failed(ItemFailure)
    }

    let id = UUID()
    let url: URL
    var phase: Phase = .scanning {
        didSet {
            if case .ready(let report) = phase {
                scanReport = report
            }
        }
    }

    /// The most recent scan, kept after cleaning so the preview can still be shown.
    private(set) var scanReport: ScanReport?

    init(url: URL) {
        self.url = url
    }

    var name: String { url.lastPathComponent }

    /// The latest scan, if the archive is waiting or being cleaned.
    var report: ScanReport? {
        switch phase {
        case .ready(let report), .cleaning(let report, _): report
        default: nil
        }
    }

    var result: CleanResult? {
        if case .cleaned(let result) = phase { result } else { nil }
    }

    var failure: ItemFailure? {
        if case .failed(let failure) = phase { failure } else { nil }
    }

    /// Scanned, has something to remove, and is not being processed.
    var needsCleaning: Bool {
        if case .ready(let report) = phase {
            return !report.isClean
        }
        return false
    }

    var isCleaned: Bool { result != nil }

    var isBusy: Bool {
        switch phase {
        case .scanning, .cleaning: true
        default: false
        }
    }

    /// The archive to show in Finder: the cleaned copy if there is one.
    var revealURL: URL {
        result?.outputURL ?? url
    }
}

/// What one cleaning run did, across all of its archives.
struct CleaningSummary: Identifiable {
    let id = UUID()
    let cleanedItems: [ArchiveItem]
    let failedItems: [ArchiveItem]
    let wasCancelled: Bool

    var results: [CleanResult] {
        cleanedItems.compactMap(\.result)
    }

    var removedCount: Int {
        results.reduce(0) { $0 + $1.removedEntries.count }
    }

    var savedBytes: UInt64 {
        results.reduce(0) { $0 + $1.savedBytes }
    }

    var outputURLs: [URL] {
        results.map(\.outputURL)
    }
}
