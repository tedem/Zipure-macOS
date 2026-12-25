//
//  ContentView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

struct ContentView: View {
    @Environment(CleanerStore.self) private var store
    @Environment(\.openWindow) private var openWindow

    @ActiveRules private var activeRules: Set<CleanupRule>
    @AppStorage(PreferenceKey.outputLocation) private var outputLocation = PreferenceDefaults
        .outputLocation
    @AppStorage(PreferenceKey.outputSuffix) private var outputSuffix = PreferenceDefaults
        .outputSuffix
    @AppStorage(PreferenceKey.confirmBeforeCleaning) private var confirmBeforeCleaning =
        PreferenceDefaults.confirmBeforeCleaning
    @AppStorage(PreferenceKey.showResults) private var showResults = PreferenceDefaults
        .showResults
    @AppStorage(PreferenceKey.revealAfterCleaning) private var revealAfterCleaning =
        PreferenceDefaults.revealAfterCleaning

    @State private var isDropTargeted = false
    @State private var previewItem: ArchiveItem?
    @State private var isConfirming = false
    @State private var missingFolderAlert = false

    var body: some View {
        @Bindable var store = store

        VStack(spacing: 0) {
            if store.items.isEmpty {
                HomeView(isTargeted: isDropTargeted, onBrowse: addArchives)
                    .padding(20)
            } else {
                ArchiveListView(onPreview: { previewItem = $0 })
                Divider()
                CleanBar(onClean: requestCleaning)
            }
        }
        .frame(minWidth: 600, minHeight: 460)
        .overlay {
            if isDropTargeted, !store.items.isEmpty {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.accentColor, lineWidth: 3)
                    .padding(4)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            store.add(urls)
            return true
        } isTargeted: {
            isDropTargeted = $0
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                ProfilePicker(style: .menu)
                    .disabled(store.isCleaning)
            }

            ToolbarItemGroup {
                Button("Add archives", systemImage: "plus", action: addArchives)
                    .help("Add ZIP archives to clean")
                    .disabled(store.isCleaning)

                Button("History", systemImage: "clock.arrow.circlepath") {
                    openWindow(id: "history")
                }
                .help("Show past cleanings")

                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
                .help("Choose what to remove and where to save")
            }
        }
        .sheet(item: $previewItem) { item in
            ArchivePreviewView(item: item)
        }
        .sheet(item: $store.lastSummary) { summary in
            CleaningResultsView(summary: summary)
        }
        .confirmationDialog(confirmationTitle, isPresented: $isConfirming) {
            Button("Clean") { chooseDestinationAndClean() }
        } message: {
            Text(
                "\(store.pendingJunkCount) items (\(store.pendingRemovableBytes.formattedByteCount)) will be left out of the cleaned copies. The originals aren't changed."
            )
        }
        .alert("The output folder is no longer available", isPresented: $missingFolderAlert) {
            Button("Choose each time") {
                outputLocation = .askEachTime
                chooseDestinationAndClean()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "It may have been moved, renamed, or deleted. You can choose a new one in Settings."
            )
        }
        .onAppear { store.rules = activeRules }
        .onChange(of: activeRules) { _, rules in
            store.rules = rules
        }
    }

    private var confirmationTitle: Text {
        let count = store.itemsNeedingCleaning.count
        return count > 1 ? Text("Clean \(count) archives?") : Text("Clean this archive?")
    }

    private func addArchives() {
        Task {
            store.add(await FileAccessCoordinator.chooseArchives())
        }
    }

    private func requestCleaning() {
        if confirmBeforeCleaning {
            isConfirming = true
        } else {
            chooseDestinationAndClean()
        }
    }

    private func chooseDestinationAndClean() {
        let targets = store.itemsNeedingCleaning
        guard let first = targets.first else { return }

        Task {
            let destination: CleanDestination

            switch outputLocation {
            case .chosenFolder:
                guard let folder = FileAccessCoordinator.outputFolder() else {
                    missingFolderAlert = true
                    return
                }
                destination = .folder(folder, suffix: outputSuffix)

            case .askEachTime where targets.count == 1:
                guard
                    let url = await FileAccessCoordinator.chooseOutputFile(
                        for: first.url, suffix: outputSuffix)
                else { return }
                destination = .file(url)

            case .askEachTime:
                guard
                    let folder = await FileAccessCoordinator.chooseFolder(
                        near: first.url,
                        message: String(
                            localized: "\(targets.count) cleaned archives will be saved here."),
                        prompt: String(localized: "Save here")
                    )
                else { return }
                destination = .folder(folder, suffix: outputSuffix)
            }

            store.clean(
                to: destination,
                showResults: showResults,
                revealWhenDone: revealAfterCleaning
            )
        }
    }
}

#Preview {
    ContentView()
        .environment(CleanerStore(history: HistoryStore(fileURL: nil)))
}
