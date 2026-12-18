//
//  HistoryView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// Past cleanings, newest first. Stored only on this Mac.
struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @State private var selection = Set<HistoryEntry.ID>()
    @State private var isConfirmingClear = false

    var body: some View {
        Group {
            if history.entries.isEmpty {
                ContentUnavailableView(
                    "No History Yet",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Archives you clean will be listed here.")
                )
            } else {
                table
            }
        }
        .frame(minWidth: 640, minHeight: 320)
        .toolbar {
            ToolbarItem {
                Button("Clear History", systemImage: "trash") {
                    isConfirmingClear = true
                }
                .disabled(history.entries.isEmpty)
                .help("Delete all history entries")
            }
        }
        .confirmationDialog("Clear the cleaning history?", isPresented: $isConfirmingClear) {
            Button("Clear History", role: .destructive) { history.clear() }
        } message: {
            Text("This only deletes the list. Your archives are not affected.")
        }
    }

    private var table: some View {
        Table(history.entries, selection: $selection) {
            TableColumn("Date") { entry in
                Text(entry.date, format: .dateTime.day().month().year().hour().minute())
                    .monospacedDigit()
            }
            .width(min: 120, ideal: 140)

            TableColumn("Archive") { entry in
                Text(entry.sourceName)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(entry.sourcePath)
            }

            TableColumn("Result") { entry in
                switch entry.outcome {
                case .cleaned:
                    Label(
                        "\(entry.removedCount) removed · \(entry.savedBytes.formattedByteCount)",
                        systemImage: "checkmark.circle.fill"
                    )
                    .labelStyle(TintedIconLabelStyle(tint: .green))
                case .failed:
                    Label(
                        entry.errorMessage ?? String(localized: "Failed"),
                        systemImage: "xmark.octagon.fill"
                    )
                    .labelStyle(TintedIconLabelStyle(tint: .red))
                    .help(entry.errorDetails ?? "")
                }
            }
            .width(min: 160, ideal: 220)

            TableColumn("Saved To") { entry in
                if let output = entry.outputURL {
                    Text(output.path(percentEncoded: false))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .foregroundStyle(.secondary)
                        .help(output.path(percentEncoded: false))
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
        }
        .contextMenu(forSelectionType: HistoryEntry.ID.self) { ids in
            let outputs = history.entries.filter { ids.contains($0.id) }.compactMap(\.outputURL)
            if !outputs.isEmpty {
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting(outputs)
                }
            }
            Button("Delete from History", role: .destructive) {
                history.remove(ids)
                selection.subtract(ids)
            }
        } primaryAction: { ids in
            let outputs = history.entries.filter { ids.contains($0.id) }.compactMap(\.outputURL)
            if !outputs.isEmpty {
                NSWorkspace.shared.activateFileViewerSelecting(outputs)
            }
        }
    }
}

private struct TintedIconLabelStyle: LabelStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            configuration.title
                .lineLimit(1)
        }
    }
}
