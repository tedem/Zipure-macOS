//
//  ProfilePicker.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// Chooses the cleaning profile. The choice is remembered between launches.
struct ProfilePicker: View {
    enum Style {
        /// A pop-up menu for toolbars.
        case menu
        /// A segmented control with a description, for the Home screen.
        case segmented
    }

    var style: Style = .menu
    @AppStorage(PreferenceKey.profile) private var profile = PreferenceDefaults.profile

    var body: some View {
        switch style {
        case .menu:
            // A Menu (not a pop-up Picker) so the toolbar draws it like its other buttons,
            // with even padding, instead of nesting a pop-up bezel inside the toolbar capsule.
            Menu {
                Picker("Profile", selection: $profile) {
                    options
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                Label {
                    Text(profile.title)
                } icon: {
                    Image(systemName: profile.symbolName)
                }
                .labelStyle(.titleAndIcon)
            }
            .menuIndicator(.visible)
            .fixedSize()
            .help("Cleaning profile: what will be removed")
            .accessibilityLabel("Cleaning profile")
            .accessibilityValue(Text(profile.title))

        case .segmented:
            VStack(spacing: 8) {
                Picker("Profile", selection: $profile) {
                    options
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                Text(profile.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Cleaning profile")
        }
    }

    private var options: some View {
        ForEach(CleaningProfile.allCases) { profile in
            Text(profile.title).tag(profile)
        }
    }
}

/// The rules that apply right now, read from the stored profile and custom selection.
@propertyWrapper
struct ActiveRules: DynamicProperty {
    @AppStorage(PreferenceKey.profile) private var profile = PreferenceDefaults.profile
    @AppStorage(PreferenceKey.customRules) private var customRules = RuleSelection()

    init() {}

    var wrappedValue: Set<CleanupRule> {
        profile.rules(custom: customRules.rules)
    }
}
