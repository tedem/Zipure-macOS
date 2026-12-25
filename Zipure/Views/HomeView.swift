//
//  HomeView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// The empty state: a drop target, a button to choose archives, and the profile.
struct HomeView: View {
    let isTargeted: Bool
    let onBrowse: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: isTargeted ? "arrow.down.doc.fill" : "doc.zipper")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(isTargeted ? Color.accentColor : .secondary)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("Clean archives. Keep what matters.")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)

                Text(
                    "Drop ZIP archives here. Zipure removes system clutter without recompressing your files, and never changes the original."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            }

            Button("Choose archives...", action: onBrowse)
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("o")
                .accessibilityHint("Opens a panel to pick ZIP archives or folders.")

            ProfilePicker(style: .segmented)
                .padding(.top, 4)

            Spacer().frame(height: 2)

            Link(destination: AppInfo.website) {
                Text("Made by \(AppInfo.developer)")
                    .font(.footnote)
            }
            .foregroundStyle(.tertiary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(isTargeted ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.05))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.secondary.opacity(0.35),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.5, dash: [7, 5])
                )
                .accessibilityHidden(true)
        }
        .animation(.easeOut(duration: 0.15), value: isTargeted)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Drop area for ZIP archives")
    }
}

#Preview {
    HomeView(isTargeted: false, onBrowse: {})
        .padding()
        .frame(width: 600, height: 480)
}
