//
//  CleanBar.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// The bar under the list: a summary or the run's progress, and the main action.
struct CleanBar: View {
    @Environment(CleanerStore.self) private var store
    @AppStorage(PreferenceKey.outputLocation) private var outputLocation = PreferenceDefaults
        .outputLocation
    let onClean: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let run = store.runProgress {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Cleaning \(run.current) of \(run.total): \(run.archiveName)")
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    ProgressView(value: store.batchProgress)
                        .accessibilityLabel("Overall progress")
                }

                Button("Cancel", role: .cancel) { store.cancelCleaning() }
                    .keyboardShortcut(.cancelAction)
            } else {
                summary
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer()

                Menu("Clear") {
                    Button("Remove finished") { store.removeFinished() }
                    Button("Remove all") { store.removeAll() }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button(action: onClean) {
                    Text(cleanButtonTitle)
                        .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(store.itemsNeedingCleaning.isEmpty)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
    }

    @ViewBuilder
    private var summary: some View {
        if store.isScanning {
            Text("Scanning archives...")
        } else if !store.itemsNeedingCleaning.isEmpty {
            Text(
                "\(store.pendingJunkCount) unwanted items · \(store.pendingRemovableBytes.formattedByteCount) to remove"
            )
        } else if store.totalSavedBytes > 0 {
            Text(
                "Done · \(store.totalRemovedCount) files removed · \(store.totalSavedBytes.formattedByteCount) saved"
            )
        } else {
            Text("Nothing to clean")
        }
    }

    private var cleanButtonTitle: LocalizedStringKey {
        let count = store.itemsNeedingCleaning.count
        // An ellipsis means a panel will ask where to save.
        switch outputLocation {
        case .askEachTime:
            return count > 1 ? "Clean \(count) archives..." : "Clean archive..."
        case .chosenFolder:
            return count > 1 ? "Clean \(count) archives" : "Clean archive"
        }
    }
}
