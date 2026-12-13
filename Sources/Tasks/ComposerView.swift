import SwiftUI

/// Pinned to the bottom of the list, always in the same place. Files dropped anywhere on
/// the list (but not on a task) wait here until the new task is named.
struct ComposerView: View {
    var accent: Color
    @Binding var pending: [URL]
    var dropTargeted: Bool
    var onSubmit: (String, [URL]) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !pending.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(pending, id: \.self) { url in
                            RemovableThumbnail(url: url, isVideo: Store.mediaKind(of: url) == .video) {
                                focused = true
                            } onRemove: {
                                withAnimation(.snappy(duration: 0.2)) { pending.removeAll { $0 == url } }
                            }
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                        }
                    }
                    .padding(.vertical, 1)
                }
                .scrollIndicators(.never)
                .padding(.leading, 27)
            }

            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .scaledFont(17)
                    .foregroundStyle(highlighted ? AnyShapeStyle(accent) : AnyShapeStyle(.tertiary))
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .scaledFont(14)
                    .focused($focused)
                    .onSubmit(submit)
                KeyHint(text.isEmpty && pending.isEmpty ? "⌘N" : "⏎")
                    .contentTransition(.opacity)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.primary.opacity(highlighted ? 0.06 : 0.04), in: .rect(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(highlighted ? AnyShapeStyle(accent.opacity(0.55)) : AnyShapeStyle(.primary.opacity(0.06)),
                              style: StrokeStyle(lineWidth: dropTargeted ? 1.5 : 1, dash: dropTargeted ? [5, 4] : []))
        }
        .animation(.easeOut(duration: 0.15), value: focused)
        .animation(.easeOut(duration: 0.12), value: dropTargeted)
        .animation(.snappy(duration: 0.25), value: pending)
        .onTapGesture { focused = true }
        .onReceive(NotificationCenter.default.publisher(for: .focusComposer)) { _ in focused = true }
    }

    private var highlighted: Bool { focused || dropTargeted }

    private var placeholder: String {
        if dropTargeted { return "Drop to start a new task" }
        return pending.isEmpty ? "New task" : "Name this task"
    }

    private func submit() {
        var title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty, let first = pending.first {
            title = first.deletingPathExtension().lastPathComponent
        }
        guard !title.isEmpty else { return }
        onSubmit(title, pending)
        text = ""
        pending = []
        focused = true
    }
}
