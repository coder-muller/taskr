import SwiftUI

struct SidebarView: View {
    @Environment(Store.self) private var store
    @Environment(\.zoom) private var zoom
    @Binding var selection: TodoList.ID?
    @AppStorage("sidebarVisible") private var sidebarVisible = true

    @State private var renaming: TodoList.ID?
    @State private var styling: TodoList.ID?
    @State private var draftName = ""
    @State private var pendingDelete: TodoList?
    @FocusState private var renameFocused: Bool

    var body: some View {
        List {
            Text("Lists")
                .scaledFont(11, weight: .semibold)
                .foregroundStyle(.tertiary)
                .padding(.leading, 8)
                .padding(.bottom, 2)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets())
                .selectionDisabled()

            ForEach(store.lists) { list in
                SidebarRow(isSelected: selection == list.id) { row(for: list) }
                    .contextMenu { menu(for: list) }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
            }
            .onMove { store.moveLists(from: $0, to: $1) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 24)
        .safeAreaInset(edge: .top, spacing: 8) {
            Button {
                NotificationCenter.default.post(name: .toggleSearch, object: nil)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12 * zoom, weight: .medium))
                        .frame(width: 20 * zoom)
                    Text("Search").scaledFont(13)
                    Spacer()
                    KeyHint("⌘K")
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.primary.opacity(0.06)))
                .contentShape(.rect)
            }
            .buttonStyle(PressableStyle(scale: 0.98))
            .padding(.top, 2)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: newList) {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 20, height: 20)
                    Text("New List")
                        .scaledFont(13)
                    Spacer()
                    Text("⇧⌘N")
                        .scaledFont(11)
                        .foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(SidebarFooterButtonStyle())
            .padding(.bottom, 10)
        }
        .onReceive(NotificationCenter.default.publisher(for: .newList)) { _ in newList() }
        .confirmationDialog(
            "Delete “\(pendingDelete?.name ?? "")”?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { list in
            Button("Delete List", role: .destructive) {
                if selection == list.id, let i = store.index(of: list.id) {
                    // Land on the neighbor, like Finder and Mail do.
                    let neighbors = store.lists.indices.filter { $0 != i }
                    let next = neighbors.first { $0 > i } ?? neighbors.last
                    selection = next.map { store.lists[$0].id }
                }
                store.deleteList(list.id)
            }
        } message: { list in
            Text(list.todos.isEmpty
                 ? "This can’t be undone."
                 : "Its \(list.todos.count) tasks and their attachments will be deleted. This can’t be undone.")
        }
    }

    @ViewBuilder
    private func row(for list: TodoList) -> some View {
        HStack(spacing: 8) {
            Button {
                styling = list.id
            } label: {
                ListIcon(color: list.color, symbol: list.symbol, size: 20 * zoom)
            }
            .buttonStyle(PressableStyle(scale: 0.88))
            .accessibilityLabel("Icon and color")
            .popover(isPresented: Binding(get: { styling == list.id },
                                          set: { if !$0 { styling = nil } }),
                     arrowEdge: .trailing) {
                ListStylePicker(listID: list.id)
            }

            if renaming == list.id {
                TextField("List name", text: $draftName)
                    .textFieldStyle(.plain)
                    .scaledFont(13)
                    .focused($renameFocused)
                    .onSubmit { commitRename() }
                    .onExitCommand { renaming = nil }
                    .onChange(of: renameFocused) { _, focused in if !focused { commitRename() } }
            } else {
                Text(list.name)
                    .scaledFont(13)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if list.openCount > 0 {
                    Text("\(list.openCount)")
                        .scaledFont(12)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: list.openCount)
                }
            }
        }
        .contentShape(.rect)
        .onTapGesture(count: 2) { startRenaming(list) }
        .simultaneousGesture(TapGesture().onEnded { selection = list.id })
    }

    @ViewBuilder
    private func menu(for list: TodoList) -> some View {
        Button("Rename") { startRenaming(list) }
        Button("Icon & Color…") { styling = list.id }
        Divider()
        Button("Delete List…", role: .destructive) { pendingDelete = list }
    }

    private func newList() {
        commitRename()
        // The name field has to be visible to type into it.
        if !sidebarVisible { withAnimation(.smooth(duration: 0.28)) { sidebarVisible = true } }
        let id = store.addList()
        selection = id
        draftName = "New List"
        renaming = id
        focusRenameField()
    }

    private func startRenaming(_ list: TodoList) {
        commitRename()
        draftName = list.name
        renaming = list.id
        focusRenameField()
    }

    /// The field is inserted in this pass; focus it on the next one so it lands.
    private func focusRenameField() {
        Task { renameFocused = true }
    }

    private func commitRename() {
        guard let id = renaming else { return }
        store.renameList(id, to: draftName)
        renaming = nil
    }
}

/// Our own selection and hover, drawn on the flat chrome, so the sidebar
/// doesn't bring a second material or a heavy system highlight.
private struct SidebarRow<Content: View>: View {
    let isSelected: Bool
    @ViewBuilder var content: Content
    @State private var hovering = false

    var body: some View {
        content
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.primary.opacity(isSelected ? 0.08 : hovering ? 0.04 : 0),
                        in: .rect(cornerRadius: 8, style: .continuous))
            .fontWeight(isSelected ? .medium : .regular)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

private struct SidebarFooterButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.primary.opacity(configuration.isPressed ? 0.10 : hovering ? 0.06 : 0),
                        in: .rect(cornerRadius: 8))
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
