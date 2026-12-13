import SwiftUI

@main
struct TaskrApp: App {
    @State private var store = Store()
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage(Zoom.key) private var zoom = 1.0
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage(CleanupInterval.key) private var cleanup = CleanupInterval.never
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Zoom.installKeyMonitor()
    }

    var body: some Scene {
        Window("Taskr", id: "main") {
            ZStack {
                if hasSeenOnboarding {
                    ContentView()
                        .transition(.opacity)
                } else {
                    OnboardingView { firstListName in
                        if let name = firstListName, store.lists.isEmpty {
                            store.addList(named: name)
                        }
                        withAnimation(.smooth(duration: 0.45)) { hasSeenOnboarding = true }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
                    .toolbar(removing: .title)
                    .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                    .ignoresSafeArea()
                }
            }
            .environment(store)
            .environment(\.zoom, zoom)
            .onChange(of: appearance, initial: true) { _, mode in mode.apply() }
            // Launch (initial), a changed setting, and coming back to the app.
            .onChange(of: cleanup, initial: true) { store.runCleanup() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { store.runCleanup() } }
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
            CommandGroup(replacing: .help) {
                Button("Show Welcome") {
                    withAnimation(.smooth(duration: 0.45)) { hasSeenOnboarding = false }
                }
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
