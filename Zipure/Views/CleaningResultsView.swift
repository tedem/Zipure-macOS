//
//  CleaningResultsView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// Shown when a cleaning run finishes: what was removed, where the result is, and any errors.
struct CleaningResultsView: View {
    let summary: CleaningSummary
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(24)

            Divider()

            List {
                ForEach(summary.cleanedItems) { item in
                    if let result = item.result {
                        Section {
                            ForEach(result.removedEntries) { entry in
                                RemovedEntryRow(entry: entry)
                            }
                        } header: {
                            ResultHeader(name: item.name, result: result)
                        }
                    }
                }

                if !summary.failedItems.isEmpty {
                    Section("Could not be cleaned") {
                        ForEach(summary.failedItems) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
                                    .font(.body.weight(.medium))
                                if let failure = item.failure {
                                    ErrorDetailsView(failure)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))

            Divider()

            HStack {
                if !summary.outputURLs.isEmpty {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting(summary.outputURLs)
                    }
                }

                Spacer()

                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(minWidth: 620, idealWidth: 700, minHeight: 460, idealHeight: 560)
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(
                systemName: summary.failedItems.isEmpty
                    ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
            )
            .font(.system(size: 40))
            .foregroundStyle(summary.failedItems.isEmpty ? .green : .orange)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(summary.wasCancelled ? "Cleaning stopped" : "Cleaning complete")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)

                Text(
                    "Removed \(summary.removedCount) files from \(summary.results.count) archives and saved \(summary.savedBytes.formattedByteCount)."
                )
                .foregroundStyle(.secondary)

                if !summary.results.isEmpty {
                    Label(
                        "Every cleaned archive was reopened and verified. Originals were not changed.",
                        systemImage: "checkmark.shield"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

/// The section header for one cleaned archive: counts, output file and size.
private struct ResultHeader: View {
    let name: String
    let result: CleanResult

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Label(name, systemImage: "doc.zipper")
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(
                    "\(result.removedEntries.count) removed · \(result.savedBytes.formattedByteCount) saved · new size \(result.cleanedSize.formattedByteCount)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                Text(result.outputURL.path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                    .textSelection(.enabled)
                    .help(result.outputURL.path(percentEncoded: false))
            }

            Spacer()

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([result.outputURL])
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Show in Finder")
            .accessibilityLabel("Show \(result.outputURL.lastPathComponent) in Finder")
        }
        .padding(.vertical, 4)
    }
}

/// One removed file: its path, category and size.
struct RemovedEntryRow: View {
    let entry: ArchiveEntry

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: entry.isDirectory ? "folder" : "doc")
                .foregroundStyle(.secondary)
                .frame(width: 16)
                .accessibilityHidden(true)

            Text(entry.path)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(entry.path)

            Spacer(minLength: 12)

            if let rule = entry.rule {
                EntryStatusTag(status: .remove(rule))
            }

            Text(entry.isDirectory ? "—" : entry.uncompressedSize.formattedByteCount)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
