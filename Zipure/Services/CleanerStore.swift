//
//  CleanerStore.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import AppKit
import Observation
import UniformTypeIdentifiers

/// The archive queue and the work done on it.
@Observable
final class CleanerStore {
    /// Where a cleaning run is: which archive, out of how many.
    struct RunProgress {
        var current: Int
        var total: Int
        var archiveName: String
    }

    private(set) var items: [ArchiveItem] = []
    private(set) var isCleaning = false
    private(set) var runProgress: RunProgress?
    /// The outcome of the most recent cleaning run, shown when it finishes.
    var lastSummary: CleaningSummary?

    /// Rules used for scanning; changing them rescans every waiting archive.
    var rules: Set<CleanupRule> = CleanupRule.defaultRules {
        didSet {
            guard rules != oldValue else { return }
            rescanWaitingItems()
        }
    }

    let history: HistoryStore
    private var cleaningTask: Task<Void, Never>?

    init(history: HistoryStore = HistoryStore()) {
        self.history = history
    }

    // MARK: - Totals

    var itemsNeedingCleaning: [ArchiveItem] {
        items.filter(\.needsCleaning)
    }

    var isScanning: Bool {
        items.contains { if case .scanning = $0.phase { true } else { false } }
    }

    var pendingJunkCount: Int {
        itemsNeedingCleaning.compactMap(\.report).reduce(0) { $0 + $1.junkEntries.count }
    }

    var pendingRemovableBytes: UInt64 {
        itemsNeedingCleaning.compactMap(\.report).reduce(0) { $0 + $1.removableBytes }
    }

    var totalSavedBytes: UInt64 {
        items.compactMap(\.result).reduce(0) { $0 + $1.savedBytes }
    }

    var totalRemovedCount: Int {
        items.compactMap(\.result).reduce(0) { $0 + $1.removedEntries.count }
    }

    /// Progress of the whole run: finished archives plus the share of the current one.
    var batchProgress: Double {
        guard let runProgress, runProgress.total > 0 else { return 0 }
        let current =
            items.lazy.compactMap { item -> Double? in
                if case .cleaning(_, let progress) = item.phase { progress } else { nil }
            }.first ?? 0
        return (Double(runProgress.current - 1) + current) / Double(runProgress.total)
    }

    // MARK: - Queue

    /// Adds archives to the queue and scans them. Folders are searched for ZIP files.
    func add(_ urls: [URL]) {
        let known = Set(items.map { $0.url.standardizedFileURL })
        var added = Set<URL>()

        for url in urls.flatMap(Self.archives(at:)) {
            let standardized = url.standardizedFileURL
            guard !known.contains(standardized), added.insert(standardized).inserted else {
                continue
            }

            let item = ArchiveItem(url: url)
            items.append(item)
            scan(item)
        }
    }

    func remove(_ item: ArchiveItem) {
        guard !item.isBusy || !isCleaning else { return }
        items.removeAll { $0.id == item.id }
    }

    func removeFinished() {
        items.removeAll { item in
            switch item.phase {
            case .cleaned, .failed: true
            case .ready(let report): report.isClean
            default: false
            }
        }
    }

    func removeAll() {
        guard !isCleaning else { return }
        items.removeAll()
    }

    func rescan(_ item: ArchiveItem) {
        guard !item.isBusy else { return }
        scan(item)
    }

    // MARK: - Cleaning

    /// Cleans the given archives, or every archive that has something to remove.
    func clean(
        _ selection: [ArchiveItem]? = nil,
        to destination: CleanDestination,
        showResults: Bool,
        revealWhenDone: Bool
    ) {
        let targets = (selection ?? itemsNeedingCleaning).filter(\.needsCleaning)
        guard !targets.isEmpty, !isCleaning else { return }

        isCleaning = true
        let rules = rules

        cleaningTask = Task {
            var cleaned: [ArchiveItem] = []
            var failed: [ArchiveItem] = []

            for (index, item) in targets.enumerated() {
                guard let report = item.report else { continue }
                if Task.isCancelled { break }

                runProgress = RunProgress(
                    current: index + 1, total: targets.count, archiveName: item.name)
                item.phase = .cleaning(report, progress: 0)

                do {
                    let result = try await Self.performClean(
                        item.url,
                        destination: destination,
                        rules: rules
                    ) { progress in
                        Task { @MainActor in
                            if case .cleaning(let report, _) = item.phase {
                                item.phase = .cleaning(report, progress: progress)
                            }
                        }
                    }
                    item.phase = .cleaned(result)
                    history.recordSuccess(source: item.url, result: result)
                    cleaned.append(item)
                } catch is CancellationError {
                    item.phase = .ready(report)
                } catch {
                    let failure = ItemFailure(error)
                    item.phase = .failed(failure)
                    history.recordFailure(source: item.url, failure: failure)
                    failed.append(item)
                }
            }

            let wasCancelled = Task.isCancelled
            isCleaning = false
            runProgress = nil
            cleaningTask = nil

            let summary = CleaningSummary(
                cleanedItems: cleaned, failedItems: failed, wasCancelled: wasCancelled)
            // Failures are always shown; successes only if the user wants a summary.
            if !failed.isEmpty || (showResults && !cleaned.isEmpty) {
                lastSummary = summary
            }

            if revealWhenDone, !summary.outputURLs.isEmpty {
                NSWorkspace.shared.activateFileViewerSelecting(summary.outputURLs)
            }
        }
    }

    func cancelCleaning() {
        cleaningTask?.cancel()
    }

    // MARK: - Background work

    private func scan(_ item: ArchiveItem) {
        item.phase = .scanning
        let rules = rules

        Task {
            do {
                let report = try await Self.performScan(item.url, rules: rules)
                // Ignore results from scans made with rules that have since changed.
                guard rules == self.rules else { return }
                item.phase = .ready(report)
            } catch {
                item.phase = .failed(ItemFailure(error))
            }
        }
    }

    private func rescanWaitingItems() {
        for item in items {
            switch item.phase {
            case .ready, .failed, .scanning: scan(item)
            case .cleaning, .cleaned: break
            }
        }
    }

    @concurrent
    private nonisolated static func performScan(
        _ url: URL,
        rules: Set<CleanupRule>
    ) async throws -> ScanReport {
        try FileAccessCoordinator.withAccess(to: [url]) {
            try ArchiveScanner.scan(url, rules: rules)
        }
    }

    @concurrent
    private nonisolated static func performClean(
        _ url: URL,
        destination: CleanDestination,
        rules: Set<CleanupRule>,
        progress: @escaping ArchiveCleaner.ProgressHandler
    ) async throws -> CleanResult {
        var scoped = [url]
        if case .folder(let folder, _) = destination {
            scoped.append(folder)
        }
        return try FileAccessCoordinator.withAccess(to: scoped) {
            try CleaningService.run(
                input: url,
                destination: destination,
                rules: rules,
                progress: progress
            )
        }
    }

    /// The ZIP archives at `url`: the file itself, or the ZIP files directly inside a folder.
    private nonisolated static func archives(at url: URL) -> [URL] {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .contentTypeKey])

        if values?.isDirectory == true {
            let contents =
                (try? FileManager.default.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: [.contentTypeKey],
                    options: [.skipsHiddenFiles]
                )) ?? []
            return contents.filter(isZipArchive).sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent)
                    == .orderedAscending
            }
        }

        return isZipArchive(url) ? [url] : []
    }

    private nonisolated static func isZipArchive(_ url: URL) -> Bool {
        if let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
            type.conforms(to: .zip)
        {
            return true
        }
        return url.pathExtension.lowercased() == "zip"
    }
}
