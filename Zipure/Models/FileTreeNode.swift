//
//  FileTreeNode.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation

/// A folder or file in the preview tree, built from an archive's flat entry list.
nonisolated struct FileTreeNode: Identifiable, Hashable, Sendable {
    enum Status: Hashable {
        case keep
        case remove(CleanupRule)
        /// A folder that contains both kept and removed items.
        case mixed
    }

    let id: String
    let name: String
    let path: String
    let isDirectory: Bool
    let size: UInt64
    let status: Status
    let isEncrypted: Bool
    let hasUnsafePath: Bool
    let fileCount: Int
    /// `nil` for files, so `List(children:)` shows no disclosure triangle.
    let children: [FileTreeNode]?

    var isRemoved: Bool {
        if case .remove = status { true } else { false }
    }

    /// Builds the tree. Folders that are only implied by file paths are added too.
    static func tree(from entries: [ArchiveEntry]) -> [FileTreeNode] {
        let root = Builder(name: "", path: "")
        for entry in entries {
            let components = PathComponents.split(entry.path)
            guard !components.isEmpty else { continue }

            var node = root
            for (index, component) in components.enumerated() {
                let isLast = index == components.count - 1
                node = node.child(
                    named: component,
                    path: components[...index].joined(separator: "/"),
                    isDirectory: !isLast || entry.isDirectory
                )
                if isLast {
                    node.entry = entry
                }
            }
        }
        return root.children.values.map { $0.build() }.sorted(by: FileTreeNode.order)
    }

    /// Filters the tree, keeping the folders that lead to a match.
    func filtered(_ isIncluded: (FileTreeNode) -> Bool) -> FileTreeNode? {
        guard let children else {
            return isIncluded(self) ? self : nil
        }
        let matches = children.compactMap { $0.filtered(isIncluded) }
        if matches.isEmpty, !isIncluded(self) {
            return nil
        }
        return FileTreeNode(
            id: id,
            name: name,
            path: path,
            isDirectory: isDirectory,
            size: size,
            status: status,
            isEncrypted: isEncrypted,
            hasUnsafePath: hasUnsafePath,
            fileCount: fileCount,
            children: isIncluded(self) && matches.isEmpty ? children : matches
        )
    }

    private static func order(_ lhs: FileTreeNode, _ rhs: FileTreeNode) -> Bool {
        if lhs.isDirectory != rhs.isDirectory {
            return lhs.isDirectory
        }
        return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }

    private final class Builder {
        let name: String
        let path: String
        var isDirectory = false
        var entry: ArchiveEntry?
        var children: [String: Builder] = [:]

        init(name: String, path: String) {
            self.name = name
            self.path = path
        }

        func child(named name: String, path: String, isDirectory: Bool) -> Builder {
            let node = children[name] ?? Builder(name: name, path: path)
            node.isDirectory = node.isDirectory || isDirectory
            children[name] = node
            return node
        }

        func build() -> FileTreeNode {
            let builtChildren = children.values.map { $0.build() }.sorted(by: FileTreeNode.order)

            guard isDirectory else {
                return FileTreeNode(
                    id: path,
                    name: name,
                    path: path,
                    isDirectory: false,
                    size: entry?.uncompressedSize ?? 0,
                    status: entry?.rule.map(Status.remove) ?? .keep,
                    isEncrypted: entry?.isEncrypted ?? false,
                    hasUnsafePath: entry?.hasUnsafePath ?? false,
                    fileCount: 1,
                    children: nil
                )
            }

            let status: Status
            if let rule = entry?.rule {
                // A removed folder takes everything inside it along.
                status = .remove(rule)
            } else if builtChildren.isEmpty || builtChildren.allSatisfy({ $0.status == .keep }) {
                status = .keep
            } else if let first = builtChildren.first, case .remove = first.status,
                builtChildren.allSatisfy({ $0.status == first.status })
            {
                status = first.status
            } else {
                status = .mixed
            }

            return FileTreeNode(
                id: path + "/",
                name: name,
                path: path,
                isDirectory: true,
                size: builtChildren.reduce(0) { $0 + $1.size },
                status: status,
                isEncrypted: false,
                hasUnsafePath: (entry?.hasUnsafePath ?? false)
                    || builtChildren.contains(where: \.hasUnsafePath),
                fileCount: builtChildren.reduce(0) { $0 + $1.fileCount },
                children: builtChildren
            )
        }
    }
}
