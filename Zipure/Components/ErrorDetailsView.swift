//
//  ErrorDetailsView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// A plain-language error message with the technical cause behind a disclosure.
struct ErrorDetailsView: View {
    let message: String
    let details: String?
    @State private var isExpanded = false

    init(_ failure: ItemFailure) {
        self.message = failure.message
        self.details = failure.details
    }

    init(message: String, details: String?) {
        self.message = message
        self.details = details
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .font(.callout)

            if let details, !details.isEmpty {
                DisclosureGroup("Technical details", isExpanded: $isExpanded) {
                    Text(details)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                }
                .font(.caption)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// "Remove" or "Keep", with the category for removed items.
struct EntryStatusTag: View {
    let status: FileTreeNode.Status

    var body: some View {
        label
            .font(.caption)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(isRemoved ? Color.orange : Color.secondary)
            .background(
                isRemoved ? AnyShapeStyle(.orange.opacity(0.12)) : AnyShapeStyle(.quaternary),
                in: Capsule()
            )
            .fixedSize()
    }

    private var isRemoved: Bool {
        if case .remove = status { true } else { false }
    }

    private var label: Text {
        switch status {
        case .keep: Text("Keep")
        case .remove(let rule): Text("Remove · \(Text(rule.title))")
        case .mixed: Text("Partly removed")
        }
    }
}

/// A highlighted note above a list, for example, about encrypted entries.
struct NoticeBanner: View {
    let systemImage: String
    let text: Text
    var tint: Color = .orange

    var body: some View {
        Label {
            text
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
        }
        .font(.callout)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}
