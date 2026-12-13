import SwiftUI
import UniformTypeIdentifiers

/// Takes a value snapshot and closures. Equatable on the snapshot, so with `.equatable()`
/// a row only re-renders when its own task or color changes, not when a sibling does.
struct TodoRow: View, Equatable {
    @Environment(\.zoom) private var zoom
    let todo: Todo
    let color: Color
    var onToggle: () -> Void
    var onRename: (String) -> Void
    var onDelete: () -> Void
    /// Constant for the whole app, so it is left out of `==`.
    let attachmentsDirectory: URL
    var onAttach: ([URL]) -> Void
    var onRemoveAttachment: (Attachment) -> Void

    @State private var draft = ""
    @State private var hovering = false
    @State private var importing = false
    @State private var dropTargeted = false
    @FocusState private var focused: Bool

    nonisolated static func == (lhs: TodoRow, rhs: TodoRow) -> Bool {
        MainActor.assumeIsolated { lhs.todo == rhs.todo && lhs.color == rhs.color }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CheckButton(isOn: todo.isDone, color: color, size: 18 * zoom, action: onToggle)
                .padding(.top, 1 * zoom)

            VStack(alignment: .leading, spacing: 8) {
                TextField("Task", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .scaledFont(14)
                    .strikethrough(todo.isDone, color: .secondary.opacity(0.6))
                    .foregroundStyle(todo.isDone ? .secondary : .primary)
                    .focused($focused)
                    .onSubmit(commit)
                    .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
                    .onChange(of: todo.title, initial: true) { _, title in draft = title }

                if !todo.attachments.isEmpty {
                    AttachmentStrip(attachments: todo.attachments, directory: attachmentsDirectory,
                                    onRemove: onRemoveAttachment)
                        .opacity(todo.isDone ? 0.55 : 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack(alignment: .trailing) {
                if !todo.attachments.isEmpty {
                    Label("\(todo.attachments.count)", systemImage: "paperclip")
                        .labelStyle(.titleAndIcon)
                        .scaledFont(11)
                        .foregroundStyle(.tertiary)
                        .opacity(hovering ? 0 : 1)
                }
                RowAction(symbol: "paperclip", help: "Attach an image or video") { importing = true }
                    .opacity(hovering ? 1 : 0)
                    .allowsHitTesting(hovering)
            }
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 10)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(.primary.opacity(hovering ? 0.035 : 0))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(.tint, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .opacity(dropTargeted ? 1 : 0)
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onDisappear { if focused { commit() } }
        .animation(.easeOut(duration: 0.12), value: dropTargeted)
        .dropDestination(for: URL.self) { urls, _ in
            guard urls.contains(where: { Store.mediaKind(of: $0) != nil }) else { return false }
            onAttach(urls)
            return true
        } isTargeted: { dropTargeted = $0 }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .movie],
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { onAttach(urls) }
        }
        .contextMenu {
            Button(todo.isDone ? "Mark as Open" : "Mark as Done", action: onToggle)
            Button("Attach Image or Video…") { importing = true }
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

private struct RowAction: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 24, height: 24)
                .background(.primary.opacity(hovering ? 0.07 : 0), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.secondary)
        .help(help)
        .onHover { hovering = $0 }
    }
}
