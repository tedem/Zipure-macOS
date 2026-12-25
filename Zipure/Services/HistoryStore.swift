//
//  HistoryStore.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation
import Observation

/// One past cleaning, as shown in the History window.
struct HistoryEntry: Codable, Identifiable, Hashable {
    enum Outcome: String, Codable {
        case cleaned
        case failed
    }

    var id = UUID()
    let date: Date
    let sourceName: String
    let sourcePath: String
    let outcome: Outcome
    let removedCount: Int
    let savedBytes: UInt64
    let outputPath: String?
    let errorMessage: String?
    let errorDetails: String?

    var outputURL: URL? {
        outputPath.map { URL(filePath: $0) }
    }
}

/// Keeps a local record of past cleanings in Application Support. Only names, paths, and
/// counts are stored; nothing leaves the Mac.
@Observable
final class HistoryStore {
    static let maximumEntries = 500

    private(set) var entries: [HistoryEntry] = []
    private let fileURL: URL?

    init(fileURL: URL? = HistoryStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    func recordSuccess(source: URL, result: CleanResult) {
        append(
            HistoryEntry(
                date: .now,
                sourceName: source.lastPathComponent,
                sourcePath: source.path(percentEncoded: false),
                outcome: .cleaned,
                removedCount: result.removedEntries.count,
                savedBytes: result.savedBytes,
                outputPath: result.outputURL.path(percentEncoded: false),
                errorMessage: nil,
                errorDetails: nil
            ))
    }

    func recordFailure(source: URL, failure: ItemFailure) {
        append(
            HistoryEntry(
                date: .now,
                sourceName: source.lastPathComponent,
                sourcePath: source.path(percentEncoded: false),
                outcome: .failed,
                removedCount: 0,
                savedBytes: 0,
                outputPath: nil,
                errorMessage: failure.message,
                errorDetails: failure.details
            ))
    }

    func remove(_ ids: Set<HistoryEntry.ID>) {
        entries.removeAll { ids.contains($0.id) }
        save()
    }

    func clear() {
        entries.removeAll()
        save()
    }

    // MARK: - Storage

    private func append(_ entry: HistoryEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.maximumEntries {
            entries.removeLast(entries.count - Self.maximumEntries)
        }
        save()
    }

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        entries = (try? JSONDecoder().decode([HistoryEntry].self, from: data)) ?? []
    }

    private func save() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(entries).write(to: fileURL, options: .atomic)
        } catch {
            // History is a convenience; failing to save it must never block cleaning.
        }
    }

    private static var defaultFileURL: URL? {
        try? FileManager.default
            .url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            )
            .appending(path: "History.json")
    }
}
