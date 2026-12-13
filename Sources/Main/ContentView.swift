import SwiftUI

struct ContentView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.zoom) private var zoom
    @AppStorage("sidebarVisible") private var sidebarVisible = true
    @AppStorage("sidebarWidth") private var sidebarWidth = 220.0
    @AppStorage("selectedListID") private var selectedListID = ""
    @State private var searching = false
    /// A task the search palette asked to show; the task view clears it once revealed.
    @State private var reveal: Todo.ID?
    @State private var dragStartWidth: Double?
    /// Live width while dragging; saved to defaults once the drag ends.
    @State private var liveWidth: Double?

    private var selection: Binding<TodoList.ID?> {
        Binding(get: { UUID(uuidString: selectedListID) },
                set: { selectedListID = $0?.uuidString ?? "" })
    }

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(selection: selection)
                .padding(.leading, 10)
                .frame(width: currentWidth * zoom)
                .frame(width: sidebarVisible ? currentWidth * zoom : 0, alignment: .leading)
                .clipped()
                .opacity(sidebarVisible ? 1 : 0)
                .allowsHitTesting(sidebarVisible)

            resizeHandle

            panel
                .padding(.trailing, 10)
                .padding(.bottom, 10)
                .padding(.leading, sidebarVisible ? 0 : 10)
        }
        .background(Theme.chrome(scheme))
        .overlay {
            // No animation: this is opened from the keyboard many times a day.
            if searching {
                ZStack(alignment: .top) {
                    Color.black.opacity(scheme == .dark ? 0.35 : 0.12)
                        .ignoresSafeArea()
                        .onTapGesture { searching = false }
                    SearchPalette(currentListID: selection.wrappedValue) { listID, todoID in
                        selection.wrappedValue = listID
                        reveal = todoID
                        searching = false
                    } onClose: {
                        searching = false
                    }
                    .padding(.top, 70)
                }
            }
        }
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .toolbar(removing: .title)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    toggleSidebar()
                } label: {
                    Label("Toggle Sidebar", systemImage: "sidebar.left")
                }
                .help("Hide or show the sidebar (⌘B)")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSidebar)) { _ in toggleSidebar() }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSearch)) { _ in searching.toggle() }
        .onAppear {
            if selection.wrappedValue.flatMap({ store.index(of: $0) }) == nil {
                selection.wrappedValue = store.lists.first?.id
            }
        }
    }

    private var currentWidth: Double { liveWidth ?? sidebarWidth }

    private func toggleSidebar() {
        withAnimation(.smooth(duration: 0.28)) { sidebarVisible.toggle() }
    }

    private var resizeHandle: some View {
        Color.clear
            .frame(width: sidebarVisible ? 6 : 0)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStartWidth ?? sidebarWidth
                        dragStartWidth = start
                        liveWidth = min(max(start + value.translation.width / zoom, 180), 340)
                    }
                    .onEnded { _ in
                        if let liveWidth { sidebarWidth = liveWidth }
                        liveWidth = nil
                        dragStartWidth = nil
                    }
            )
    }

    @ViewBuilder
    private var panel: some View {
        Group {
            if let id = selection.wrappedValue, store.index(of: id) != nil {
                TodoListView(listID: id, reveal: $reveal)
                .id(id)
            } else {
                VStack(spacing: 16) {
                    EmptyState(symbol: "tray",
                               title: store.lists.isEmpty ? "No lists yet" : "Pick a list",
                               message: store.lists.isEmpty
                                   ? "Lists keep different kinds of tasks apart."
                                   : "Choose a list in the sidebar to see its tasks.")
                    if store.lists.isEmpty {
                        Button("New List") { selection.wrappedValue = store.addList() }
                            .buttonStyle(.glassProminent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Theme.panel(scheme), in: .rect(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.panelBorder(scheme))
        }
        .shadow(color: .black.opacity(scheme == .dark ? 0.25 : 0.04), radius: 6, y: 1)
    }
}
