//
//  ZipureApp.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import SwiftUI

@main
struct ZipureApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        Window(AppInfo.name, id: "main") {
            ContentView()
                .environment(appDelegate.store)
        }
        .defaultSize(width: 680, height: 520)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About \(AppInfo.name)") {
                    AppInfo.showAboutPanel()
                }
            }

            CommandGroup(replacing: .newItem) {
                Button("Add archives...") {
                    Task {
                        appDelegate.store.add(await FileAccessCoordinator.chooseArchives())
                    }
                }
                .keyboardShortcut("o")
                .disabled(appDelegate.store.isCleaning)
            }

            CommandGroup(after: .windowArrangement) {
                OpenHistoryButton()
            }

            CommandGroup(replacing: .help) {
                Button("\(AppInfo.name) website") {
                    AppInfo.openWebsite()
                }
            }
        }

        Window("History", id: "history") {
            HistoryView()
                .environment(appDelegate.store.history)
        }
        .defaultSize(width: 760, height: 420)

        Settings {
            SettingsView()
        }
    }
}

/// Handles app-level events: archives opened from the Finder or dropped on the Dock icon.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = CleanerStore()

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Settings saved by earlier versions that are no longer used.
        for key in PreferenceKey.retired {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        store.add(urls)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// Opens the History window (⌘Y).
private struct OpenHistoryButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("History") {
            openWindow(id: "history")
        }
        .keyboardShortcut("y")
    }
}
