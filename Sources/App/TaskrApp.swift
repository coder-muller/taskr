import SwiftUI

@main
struct TaskrApp: App {
    @State private var store = Store()

    var body: some Scene {
        Window("Taskr", id: "main") {
            ContentView()
                .environment(store)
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
                Button("Search…") { NotificationCenter.default.post(name: .toggleSearch, object: nil) }
                    .keyboardShortcut("k")
            }
        }
    }
}

extension Notification.Name {
    static let newList = Notification.Name("taskr.newList")
    static let focusComposer = Notification.Name("taskr.focusComposer")
    static let toggleSidebar = Notification.Name("taskr.toggleSidebar")
    static let toggleSearch = Notification.Name("taskr.toggleSearch")
}
