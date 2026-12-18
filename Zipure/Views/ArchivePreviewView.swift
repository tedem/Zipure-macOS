//
//  ArchivePreviewView.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

/// The full contents of an archive as a tree, with what will be removed and what is kept.
struct ArchivePreviewView: View {
    enum Filter: Hashable, CaseIterable, Identifiable {
        case all, remove, keep
        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .all: "All"
            case .remove: "Remove"
            case .keep: "Keep"
            }
        }
    }

    let item: ArchiveItem
    @Environment(\.dismiss) private var dismiss

    @State private var filter = Filter.all
    @State private var searchText = ""
    @State private var tree: [FileTreeNode] = []

    /// The latest scan; it stays available after the archive has been cleaned.
    private var report: ScanReport? { item.scanReport }

    private var visibleTree: [FileTreeNode] {
        guard filter != .all || !searchText.isEmpty else { return tree }
        return tree.compactMap { node in
            node.filtered { node in
                let matchesFilter: Bool =
                    switch filter {
                    case .all: true
                    case .remove: node.isRemoved
                    case .keep: !node.isDirectory && node.status == .keep
                    }
                let matchesSearch =
                    searchText.isEmpty || node.name.localizedCaseInsensitiveContains(searchText)
                return matchesFilter && matchesSearch
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(20)

            if let report {
                notices(for: report)
            }

            Divider()

            List(visibleTree, children: \.children) { node in
                FileTreeRow(node: node)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .overlay {
                if visibleTree.isEmpty, !tree.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .searchable(text: $searchText, placement: .toolbar, prompt: "Search")

            Divider()

            HStack {
                Picker("Show", selection: $filter) {
                    ForEach(Filter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("Show")

                Spacer()

                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(minWidth: 640, idealWidth: 720, minHeight: 480, idealHeight: 580)
        .task(id: report?.entryCount) {
            guard let entries = report?.entries else { return }
            tree = await Task.detached(priority: .userInitiated) {
                FileTreeNode.tree(from: entries)
            }.value
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "doc.zipper")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)

                if let report {
                    Text(
                        "\(report.entryCount) items · \(report.fileSize.formattedByteCount) · \(report.junkEntries.count) to remove (\(report.removableBytes.formattedByteCount))"
                    )
                    .foregroundStyle(.secondary)

                    Text(
                        "Cleaned archive: about \(report.expectedOutputSize.formattedByteCount), \(report.keptEntryCount) items kept."
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func notices(for report: ScanReport) -> some View {
        let encrypted = report.encryptedEntryCount
        let unsafe = report.unsafePathCount

        if encrypted > 0 || unsafe > 0 {
            VStack(spacing: 8) {
                if encrypted > 0 {
                    NoticeBanner(
                        systemImage: "lock.fill",
                        text: Text(
                            "This archive contains \(encrypted) password-protected items. They are kept exactly as they are; no password is needed."
                        ),
                        tint: .blue
                    )
                }
                if unsafe > 0 {
                    NoticeBanner(
                        systemImage: "exclamationmark.shield.fill",
                        text: Text(
                            "\(unsafe) items have paths that point outside the archive folder (such as ../). Zipure never extracts files, but be careful when opening this archive with other tools."
                        )
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        }
    }
}

/// One file or folder in the preview tree.
struct FileTreeRow: View {
    let node: FileTreeNode

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: node.isDirectory ? "folder" : "doc")
                .foregroundStyle(node.isRemoved ? Color.orange : Color.secondary)
                .frame(width: 16)
                .accessibilityHidden(true)

            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)
                .strikethrough(node.isRemoved, color: .orange)
                .foregroundStyle(node.isRemoved ? .secondary : .primary)
                .help(node.path)

            if node.isEncrypted {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.blue)
                    .help("Password-protected")
            }
            if node.hasUnsafePath {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .help("Path points outside the archive folder")
            }

            Spacer(minLength: 12)

            Text(kind)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)

            Text(node.size.formattedByteCount)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 70, alignment: .trailing)

            EntryStatusTag(status: node.status)
                .frame(minWidth: 70, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var kind: String {
        if node.isDirectory {
            return String(localized: "\(node.fileCount) files")
        }
        let ext = (node.name as NSString).pathExtension
        return ext.isEmpty ? String(localized: "File") : ext.uppercased()
    }

    private var accessibilityText: Text {
        let action: Text =
            switch node.status {
            case .keep: Text("kept")
            case .remove(let rule): Text("will be removed, \(Text(rule.title))")
            case .mixed: Text("partly removed")
            }
        let type = node.isDirectory ? Text("Folder") : Text("File")
        return Text("\(type) \(node.name), \(node.size.formattedByteCount), \(action)")
    }
}
