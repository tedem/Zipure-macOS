//
//  SettingsView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(PreferenceKey.profile) private var profile = PreferenceDefaults.profile
    @AppStorage(PreferenceKey.customRules) private var customRules = RuleSelection()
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

    @State private var outputFolder = FileAccessCoordinator.outputFolder()

    private var activeRules: Set<CleanupRule> {
        profile.rules(custom: customRules.rules)
    }

    var body: some View {
        Form {
            cleaningSection
            outputSection
            afterCleaningSection
            aboutSection
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Sections

    private var cleaningSection: some View {
        Section {
            Picker("Profile", selection: $profile) {
                ForEach(CleaningProfile.allCases) { profile in
                    Text(profile.title).tag(profile)
                }
            }
            .pickerStyle(.segmented)

            ForEach(CleanupRule.allCases) { rule in
                Toggle(isOn: binding(for: rule)) {
                    Label {
                        Text(rule.title)
                        Text(rule.summary)
                    } icon: {
                        Image(systemName: rule.symbolName)
                    }
                }
            }
        } header: {
            Text("Remove")
        } footer: {
            if activeRules.isEmpty {
                Text("Turn on at least one category to clean archives.")
                    .foregroundStyle(.orange)
            } else {
                Text(profile.summary)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var outputSection: some View {
        Section("Output") {
            Picker("Save cleaned archives", selection: $outputLocation) {
                Text("Ask each time").tag(OutputLocation.askEachTime)
                Text("In a chosen folder").tag(OutputLocation.chosenFolder)
            }
            .pickerStyle(.radioGroup)
            .onChange(of: outputLocation) { _, location in
                if location == .chosenFolder, outputFolder == nil {
                    chooseOutputFolder()
                }
            }

            if outputLocation == .chosenFolder {
                LabeledContent("Folder") {
                    HStack {
                        if let outputFolder {
                            Label(
                                outputFolder.lastPathComponent,
                                systemImage: "folder"
                            )
                            .help(outputFolder.path(percentEncoded: false))
                        } else {
                            Text("None").foregroundStyle(.secondary)
                        }
                        Button("Choose...", action: chooseOutputFolder)
                    }
                }
            }

            TextField(
                "File name suffix", text: $outputSuffix,
                prompt: Text(verbatim: CleanDestination.defaultSuffix))
            LabeledContent("Example") {
                Text(verbatim: "Photos.zip → \(exampleName)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Label(
                "The original archive is never changed, moved, or overwritten.",
                systemImage: "lock.shield"
            )
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }

    private var afterCleaningSection: some View {
        Section("Cleaning") {
            Toggle("Ask for confirmation before cleaning", isOn: $confirmBeforeCleaning)
            Toggle("Show results when done", isOn: $showResults)
            Toggle("Show in Finder when done", isOn: $revealAfterCleaning)
        }
    }

    private var aboutSection: some View {
        Section {
            LabeledContent("Version") {
                Text("\(AppInfo.version) (\(AppInfo.build))")
            }
            LabeledContent("Developer") {
                Link(AppInfo.developer, destination: AppInfo.website)
            }
        } footer: {
            Text(AppInfo.copyright)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Actions

    private var exampleName: String {
        let folder = URL(filePath: "/nonexistent", directoryHint: .isDirectory)
        return CleaningService.uniqueURL(
            for: folder.appending(path: "Photos.zip"),
            in: folder,
            suffix: outputSuffix
        ).lastPathComponent
    }

    /// Changing a category switches to the Custom profile, starting from the current rules.
    private func binding(for rule: CleanupRule) -> Binding<Bool> {
        Binding(
            get: { activeRules.contains(rule) },
            set: { isOn in
                var rules = activeRules
                if isOn {
                    rules.insert(rule)
                } else {
                    rules.remove(rule)
                }
                customRules = RuleSelection(rules: rules)
                profile = .custom
            }
        )
    }

    private func chooseOutputFolder() {
        Task {
            guard
                let folder = await FileAccessCoordinator.chooseFolder(
                    message: String(localized: "Cleaned archives will be saved in this folder."))
            else {
                if outputFolder == nil {
                    outputLocation = .askEachTime
                }
                return
            }
            try? FileAccessCoordinator.saveOutputFolder(folder)
            outputFolder = FileAccessCoordinator.outputFolder()
            if outputFolder == nil {
                outputLocation = .askEachTime
            }
        }
    }
}

#Preview {
    SettingsView()
}
