import AppKit
import DialCore
import SwiftUI

// Dial.app: the coffee log built around grinder settings. The bag on the shelf
// shows its setting large; a new bag gets a starting setting from its neighbors.

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        // Dev aid: DIAL_THEME=dark|light pins the appearance, for screenshots.
        switch ProcessInfo.processInfo.environment["DIAL_THEME"] {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }

        // `swift run` has no bundle, so the Dock would show the generic icon.
        if Bundle.main.bundleIdentifier == nil {
            let png = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../assets/icon.png")
            NSApp.applicationIconImage = NSImage(contentsOf: png.standardized)
        }
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct DialApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Dial", id: "main") { MainWindow() }
            .windowStyle(.hiddenTitleBar)
            .windowBackgroundDragBehavior(.enabled)
            .defaultSize(width: 760, height: 640)
            .commands {
                CommandGroup(replacing: .newItem) {
                    Button("New Bag…") { Model.shared.adding = true }.keyboardShortcut("n")
                }
            }
    }
}
