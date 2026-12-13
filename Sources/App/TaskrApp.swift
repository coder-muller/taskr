import SwiftUI

@main
struct TaskrApp: App {
    @State private var store = Store()
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(Zoom.key) private var zoom = 1.0

    init() {
        Zoom.installKeyMonitor()
    }

    var body: some Scene {
        Window("Taskr", id: "main") {
            ContentView()
                .environment(store)
                .environment(\.zoom, zoom)
                .onChange(of: appearance, initial: true) { _, mode in mode.apply() }
                .tint(Theme.accent)
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 980, height: 660)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New List") { NotificationCenter.default.post(name: .newList, object: nil) }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                Button("New Task") { NotificationCenter.default.post(name: .focusComposer, object: nil) }
                    .keyboardShortcut("n")
            }
            CommandGroup(replacing: .sidebar) {
                Button("Toggle Sidebar") { NotificationCenter.default.post(name: .toggleSidebar, object: nil) }
                    .keyboardShortcut("b")
                Divider()
                Button("Actual Size") { Zoom.reset() }
                    .keyboardShortcut("0")
                Button("Zoom In") { Zoom.zoomIn() }
                    .keyboardShortcut("+")
                Button("Zoom Out") { Zoom.zoomOut() }
                    .keyboardShortcut("-")
                Divider()
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
                Divider()
                Button("Search…") { NotificationCenter.default.post(name: .toggleSearch, object: nil) }
                    .keyboardShortcut("k")
            }
        }

        Settings {
            SettingsView()
                .environment(\.zoom, 1)
        }
        .windowResizability(.contentSize)
    }
}

extension Notification.Name {
    static let newList = Notification.Name("taskr.newList")
    static let focusComposer = Notification.Name("taskr.focusComposer")
    static let toggleSidebar = Notification.Name("taskr.toggleSidebar")
    static let toggleSearch = Notification.Name("taskr.toggleSearch")
}
