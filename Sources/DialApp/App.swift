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
            .defaultSize(width: 760, height: 600)
            .commands {
                CommandGroup(replacing: .newItem) {
                    Button("New Bag…") { Model.shared.adding = true }.keyboardShortcut("n")
                }
            }
    }
}

struct MainWindow: View {
    @Bindable private var model = Model.shared
    @AppStorage("sort") private var sort = 0

    var body: some View {
        VStack(spacing: 0) {
            strip
            ScreenView(sort: sort)
                .padding(EdgeInsets(top: 10, leading: 14, bottom: 4, trailing: 14))
            controls
        }
        .frame(minWidth: 700, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        .background(Theme.face)
        .ignoresSafeArea()
        .sheet(isPresented: $model.adding) { NewBagPanel() }
    }

    /// Wordmark and the status LCD, beside the traffic lights.
    private var strip: some View {
        HStack(spacing: 10) {
            Text("DIAL").font(.din(15)).tracking(3).foregroundStyle(Theme.ink)
            Spacer(minLength: 10)
            if let f = model.failure {
                LCD(text: f, color: Theme.error).help("The log is at \(Store.url.path).")
            } else {
                LCD(text: "\(model.bags.count) BAGS · \(model.shelf.count) ON SHELF")
            }
        }
        .padding(.leading, 80)
        .padding(.trailing, 14)
        .frame(height: 32)
    }

    /// The knob, rating and shelf switch act on the selected bag.
    private var controls: some View {
        let bag = model.selected
        let id = bag?.id
        return HStack(alignment: .top, spacing: 0) {
            Control(label: "SORT", top: 15) {
                PositionSwitch(options: ["GRIND", "RATING", "NEWEST"], selected: Binding(get: { sort }, set: { sort = $0 ?? 0 }),
                               segment: 62, name: "Sort")
            }
            Control(label: "GRIND") {
                Knob(value: bag.flatMap(model.setting(for:)), range: model.scale, enabled: bag != nil,
                     set: { g in if let id { model.change(id) { $0.grind = g } } },
                     reset: { if let id { model.change(id) { $0.grind = nil } } })
                    .id(id)
            }
            .fixedSize()
            .padding(.leading, 28)
            Control(label: "RATING", top: 15) {
                PositionSwitch(options: ["1", "2", "3", "4", "5"],
                               selected: Binding(get: { bag?.rating.map { $0 - 1 } }, set: { r in
                                   if let id { model.change(id) { $0.rating = r.map { $0 + 1 } } }
                               }),
                               segment: 26, clearable: true, enabled: bag != nil, name: "Rating")
            }
            .padding(.leading, 28)
            Control(label: "ON SHELF", top: 17) {
                ToggleSwitch(on: bag?.onShelf ?? false, enabled: bag != nil) {
                    if let id { model.change(id) { $0.onShelf.toggle() } }
                }
            }
            .padding(.leading, 28)
            Spacer(minLength: 20)
            Control(label: "⌘N", top: 15) {
                HardwareKey(legend: "NEW BAG", lit: true) { model.adding = true }
            }
        }
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 10, trailing: 16))
    }
}
