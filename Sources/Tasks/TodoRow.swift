import SwiftUI

/// Takes a value snapshot and closures. Equatable on the snapshot, so with `.equatable()`
/// a row only re-renders when its own task or color changes, not when a sibling does.
struct TodoRow: View, Equatable {
    @Environment(\.zoom) private var zoom
    let todo: Todo
    let color: Color
    var onToggle: () -> Void
    var onRename: (String) -> Void
    var onDelete: () -> Void

    @State private var draft = ""
    @State private var hovering = false
    @FocusState private var focused: Bool

    nonisolated static func == (lhs: TodoRow, rhs: TodoRow) -> Bool {
        MainActor.assumeIsolated { lhs.todo == rhs.todo && lhs.color == rhs.color }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CheckButton(isOn: todo.isDone, color: color, size: 18 * zoom, action: onToggle)
                .padding(.top, 1 * zoom)

            TextField("Task", text: $draft, axis: .vertical)
                .textFieldStyle(.plain)
                .scaledFont(14)
                .strikethrough(todo.isDone, color: .secondary.opacity(0.6))
                .foregroundStyle(todo.isDone ? .secondary : .primary)
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
                .onChange(of: todo.title, initial: true) { _, title in draft = title }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 10)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(.primary.opacity(hovering ? 0.035 : 0))
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onDisappear { if focused { commit() } }
        .contextMenu {
            Button(todo.isDone ? "Mark as Open" : "Mark as Done", action: onToggle)
            Divider()
            Button("Delete Task", role: .destructive, action: onDelete)
        }
    }

    private func commit() {
        // A title is one line; a pasted or typed line break becomes a space.
        let trimmed = draft.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            draft = todo.title
        } else if trimmed != todo.title {
            onRename(trimmed)
        }
    }
}
