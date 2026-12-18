//
//  AppInfo.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import AppKit

/// Product and developer information shown throughout the app.
enum AppInfo {
    static let name = "Zipure"
    static let developer = "tedem"
    static let websiteAddress = "https://tedem.dev"

    static var website: URL {
        URL(string: websiteAddress) ?? URL(filePath: "/")
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    static var copyright: String {
        Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String
            ?? "© 2026 \(developer)"
    }

    static func openWebsite() {
        NSWorkspace.shared.open(website)
    }

    /// Shows the standard About panel with developer credits.
    static func showAboutPanel() {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        let body: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph,
        ]

        let credits = NSMutableAttributedString(
            string: String(localized: "Removes macOS and Windows clutter from ZIP archives.")
                + "\n\n" + String(localized: "Developed by") + " ",
            attributes: body
        )

        var link = body
        link[.link] = website
        credits.append(NSAttributedString(string: developer, attributes: link))

        NSApplication.shared.activate()
        NSApplication.shared.orderFrontStandardAboutPanel(options: [
            .applicationName: name,
            .credits: credits,
        ])
    }
}
