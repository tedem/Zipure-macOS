//
//  ArchiveListView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

struct ArchiveListView: View {
    @Environment(CleanerStore.self) private var store
    let onPreview: (ArchiveItem) -> Void

    var body: some View {
        List {
            ForEach(store.items) { item in
                ArchiveRow(item: item, onPreview: { onPreview(item) })
                    .contextMenu { contextMenu(for: item) }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
        .accessibilityLabel("Archives")
    }

    @ViewBuilder
    private func contextMenu(for item: ArchiveItem) -> some View {
        Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([item.revealURL])
        }

        if item.scanReport != nil {
            Button("Preview contents...") { onPreview(item) }
        }

        Button("Scan again") { store.rescan(item) }
            .disabled(item.isBusy)

        Divider()

        Button("Remove from list", role: .destructive) { store.remove(item) }
            .disabled(item.isBusy && store.isCleaning)
    }
}

/// One archive and its current state.
struct ArchiveRow: View {
    let item: ArchiveItem
    let onPreview: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "doc.zipper")
                .font(.title2)
                .foregroundStyle(iconStyle)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)

                status
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let failure = item.failure {
                    ErrorDetailsView(failure)
                        .padding(.top, 2)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 12)

            accessory
                .frame(minHeight: 28)
        }
        .padding(.vertical, 4)
        .help(item.url.path(percentEncoded: false))
    }

    private var iconStyle: Color {
        switch item.phase {
        case .cleaned: .green
        case .failed: .red
        case .ready(let report) where report.isClean: .green
        case .ready: .orange
        default: .secondary
        }
    }

    @ViewBuilder
    private var status: some View {
        switch item.phase {
        case .scanning:
            Text("Scanning...")
        case .ready(let report) where report.isClean:
            Text("Already clean · \(report.entryCount) items")
        case .ready(let report):
            Text(
                "\(report.junkEntries.count) unwanted of \(report.entryCount) items · \(report.removableBytes.formattedByteCount)"
            )
        case .cleaning:
            Text("Cleaning and verifying...")
        case .cleaned(let result):
            Text(
                "Removed \(result.removedEntries.count) files · saved \(result.savedBytes.formattedByteCount) · \(result.outputURL.lastPathComponent)"
            )
        case .failed:
            Text("Couldn't be cleaned")
        }
    }

    @ViewBuilder
    private var accessory: some View {
        switch item.phase {
        case .scanning:
            ProgressView()
                .controlSize(.small)
                .accessibilityLabel("Scanning")

        case .ready(let report) where report.isClean:
            HStack(spacing: 6) {
                previewButton
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .help("Nothing to remove")
                    .accessibilityLabel("Already clean")
            }

        case .ready(let report):
            Button(action: onPreview) {
                Text("^[\(report.junkEntries.count) item](inflect: true)")
                    .monospacedDigit()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.orange)
            .help("Preview what will be removed")
            .accessibilityLabel("Preview: \(report.junkEntries.count) items will be removed")

        case .cleaning(_, let progress):
            ProgressView(value: progress)
                .frame(width: 110)
                .accessibilityLabel("Cleaning")

        case .cleaned(let result):
            HStack(spacing: 6) {
                Button(action: onPreview) {
                    Label(
                        "\(result.removedEntries.count) removed",
                        systemImage: "checkmark.circle.fill"
                    )
                    .monospacedDigit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.green)
                .help("Show which files were removed")

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([result.outputURL])
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Show in Finder")
                .accessibilityLabel("Show cleaned archive in Finder")
            }

        case .failed:
            EmptyView()
        }
    }

    private var previewButton: some View {
        Button(action: onPreview) {
            Image(systemName: "list.bullet.indent")
        }
        .buttonStyle(.borderless)
        .help("Preview contents")
        .accessibilityLabel("Preview contents")
    }
}
