import SwiftUI

enum SearchScope: Hashable { case list, all }

/// A command-palette style search that floats over the window. Opened from the
/// keyboard many times a day, so it appears and disappears without animation.
/// The query lives here, so typing never re-renders the task list behind it.
struct SearchPalette: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    let currentListID: TodoList.ID?
    var onOpen: (TodoList.ID, Todo.ID) -> Void
    var onClose: () -> Void

    @State private var query = ""
    @State private var scope: SearchScope = .all
    @State private var selectedIndex = 0
    @FocusState private var fieldFocused: Bool

    private static let maxHits = 50

    /// Just what a row needs, so a hit doesn't drag a whole task along.
    private struct Hit: Identifiable {
        let listID: TodoList.ID
        let listName: String
        let listColor: ListColor
        let id: Todo.ID
        let title: String
        let isDone: Bool
    }

    /// One linear pass over the tasks that stops at the 50th hit.
    private func search(_ needle: String) -> [Hit] {
        guard !needle.isEmpty else { return [] }
        var result: [Hit] = []
        result.reserveCapacity(Self.maxHits)
        for list in store.lists where scope == .all || list.id == currentListID {
            for todo in list.todos where todo.title.localizedStandardContains(needle) {
                result.append(Hit(listID: list.id, listName: list.name, listColor: list.color,
                                  id: todo.id, title: todo.title, isDone: todo.isDone))
                if result.count == Self.maxHits { return result }
            }
        }
        return result
    }

    var body: some View {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let hits = search(needle)
        VStack(spacing: 0) {
            field(hits)
            if !needle.isEmpty {
                Divider().opacity(0.6)
                if hits.isEmpty {
                    Text("No tasks match “\(query)”")
                        .scaledFont(13)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                } else {
                    results(hits, needle: needle)
                }
            }
            Divider().opacity(0.6)
            footer
        }
        .frame(width: 580)
        .background(Theme.panel(scheme), in: .rect(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.panelBorder(scheme))
        }
        .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.18), radius: 40, y: 18)
        .onAppear { fieldFocused = true }
        .onChange(of: query) { selectedIndex = 0 }
        .onChange(of: scope) { selectedIndex = 0 }
    }

    private func field(_ hits: [Hit]) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .scaledFont(16, weight: .medium)
                .foregroundStyle(.secondary)
            TextField(scope == .all ? "Search all lists" : "Search this list", text: $query)
                .textFieldStyle(.plain)
                .scaledFont(17)
                .focused($fieldFocused)
                .onSubmit { open(hits.indices.contains(selectedIndex) ? hits[selectedIndex] : nil) }
                .onKeyPress(.downArrow) { move(1, count: hits.count); return .handled }
                .onKeyPress(.upArrow) { move(-1, count: hits.count); return .handled }
                .onKeyPress(.tab) { toggleScope(); return .handled }
                .onExitCommand(perform: onClose)
            ScopeToggle(scope: $scope, hasCurrentList: currentListID != nil)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
    }

    private func results(_ hits: [Hit], needle: String) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                        if scope == .all, index == 0 || hits[index - 1].listID != hit.listID {
                            HStack(spacing: 6) {
                                ListIcon(color: hit.listColor, size: 14)
                                Text(hit.listName)
                            }
                            .scaledFont(11, weight: .semibold)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.top, index == 0 ? 4 : 10)
                            .padding(.bottom, 2)
                        }
                        ResultRow(title: hit.title, needle: needle, isDone: hit.isDone,
                                  color: hit.listColor.color, selected: index == selectedIndex)
                            .id(hit.id)
                            .onHover { if $0 { selectedIndex = index } }
                            .onTapGesture { open(hit) }
                    }
                }
                .padding(8)
            }
            .frame(maxHeight: 340)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: selectedIndex) { _, index in
                if hits.indices.contains(index) { proxy.scrollTo(hits[index].id) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            hint("↑↓", "to move")
            hint("⏎", "to open")
            hint("⇥", "to switch scope")
            Spacer()
            hint("esc", "to close")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    private func hint(_ keys: String, _ label: String) -> some View {
        HStack(spacing: 5) {
            KeyHint(keys)
            Text(label).scaledFont(11).foregroundStyle(.tertiary)
        }
    }

    private func move(_ delta: Int, count: Int) {
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    private func toggleScope() {
        guard currentListID != nil else { return }
        scope = scope == .all ? .list : .all
    }

    private func open(_ hit: Hit?) {
        guard let hit else { return }
        onOpen(hit.listID, hit.id)
    }
}

private struct ScopeToggle: View {
    @Binding var scope: SearchScope
    let hasCurrentList: Bool

    var body: some View {
        HStack(spacing: 2) {
            chip("All Lists", .all)
            if hasCurrentList { chip("This List", .list) }
        }
        .padding(2)
        .background(.primary.opacity(0.05), in: .capsule)
    }

    private func chip(_ title: String, _ value: SearchScope) -> some View {
        Button { scope = value } label: {
            Text(title)
                .scaledFont(11, weight: .medium)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(scope == value ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.clear), in: .capsule)
                .foregroundStyle(scope == value ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

private struct ResultRow: View {
    let title: String
    let needle: String
    let isDone: Bool
    let color: Color
    let selected: Bool
    @Environment(\.zoom) private var zoom

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14 * zoom))
                .foregroundStyle(isDone ? AnyShapeStyle(color) : AnyShapeStyle(.tertiary))
            Text(highlighted)
                .scaledFont(14)
                .foregroundStyle(isDone ? .secondary : .primary)
                .strikethrough(isDone, color: .secondary.opacity(0.6))
                .lineLimit(1)
            Spacer(minLength: 8)
            if selected {
                Image(systemName: "return")
                    .scaledFont(11, weight: .semibold)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.primary.opacity(selected ? 0.07 : 0), in: .rect(cornerRadius: 8, style: .continuous))
        .contentShape(.rect)
    }

    /// The matched part of the title in the list color, semibold.
    private var highlighted: AttributedString {
        var text = AttributedString(title)
        if let range = title.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]),
           let lower = AttributedString.Index(range.lowerBound, within: text),
           let upper = AttributedString.Index(range.upperBound, within: text) {
            text[lower..<upper].font = .system(size: 14 * zoom, weight: .semibold)
            text[lower..<upper].foregroundColor = color
        }
        return text
    }
}
