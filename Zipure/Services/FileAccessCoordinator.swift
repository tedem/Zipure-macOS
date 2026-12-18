//
//  FileAccessCoordinator.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import AppKit
import UniformTypeIdentifiers

/// File access inside the App Sandbox. Zipure only reaches files and folders the user
/// picks in a panel, drops on the window or opens with the app; the default output folder is
/// remembered with a security-scoped bookmark the user creates in Settings.
enum FileAccessCoordinator {
    // MARK: - Panels

    /// Lets the user pick one or more ZIP archives, or folders containing them.
    static func chooseArchives() async -> [URL] {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Add ZIP Archives")
        panel.prompt = String(localized: "Add")
        panel.allowedContentTypes = [.zip]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true

        guard await panel.begin() == .OK else { return [] }
        return panel.urls
    }

    /// Asks where to save a single cleaned archive, suggesting `name-cleaned.zip`.
    static func chooseOutputFile(for input: URL, suffix: String) async -> URL? {
        let folder = input.deletingLastPathComponent()
        let panel = NSSavePanel()
        panel.title = String(localized: "Save Cleaned Archive")
        panel.prompt = String(localized: "Save")
        panel.allowedContentTypes = [.zip]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.directoryURL = folder
        panel.nameFieldStringValue =
            CleaningService.uniqueURL(for: input, in: folder, suffix: suffix).lastPathComponent

        guard await panel.begin() == .OK else { return nil }
        return panel.url
    }

    /// Asks for a folder to save cleaned archives into.
    static func chooseFolder(
        near input: URL? = nil,
        message: String? = nil,
        prompt: String = String(localized: "Choose")
    ) async -> URL? {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Choose Where to Save")
        panel.message = message ?? ""
        panel.prompt = prompt
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = input?.deletingLastPathComponent()

        guard await panel.begin() == .OK else { return nil }
        return panel.url
    }

    // MARK: - Default output folder

    /// Remembers `folder` as the default output folder.
    static func saveOutputFolder(_ folder: URL) throws {
        let bookmark = try folder.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        UserDefaults.standard.set(bookmark, forKey: PreferenceKey.outputFolderBookmark)
    }

    static func forgetOutputFolder() {
        UserDefaults.standard.removeObject(forKey: PreferenceKey.outputFolderBookmark)
    }

    /// The default output folder, or `nil` if none was chosen or it no longer exists.
    static func outputFolder() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: PreferenceKey.outputFolderBookmark)
        else {
            return nil
        }

        var isStale = false
        guard
            let url = try? URL(
                resolvingBookmarkData: data,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ),
            FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
        else {
            return nil
        }

        if isStale {
            try? saveOutputFolder(url)
        }
        return url
    }

    // MARK: - Security scope

    /// Runs `body` with access to every given security-scoped URL.
    nonisolated static func withAccess<T>(to urls: [URL], _ body: () throws -> T) throws -> T {
        let started = urls.filter { $0.startAccessingSecurityScopedResource() }
        defer {
            for url in started {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try body()
    }
}
