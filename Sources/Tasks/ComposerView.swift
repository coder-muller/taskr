import SwiftUI

/// Pinned to the bottom of the list, always in the same place.
struct ComposerView: View {
    var accent: Color
    var onSubmit: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle.fill")
                .scaledFont(17)
                .foregroundStyle(focused ? AnyShapeStyle(accent) : AnyShapeStyle(.tertiary))
            TextField("New task", text: $text)
                .textFieldStyle(.plain)
                .scaledFont(14)
                .focused($focused)
                .onSubmit(submit)
            KeyHint(text.isEmpty ? "⌘N" : "⏎")
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.primary.opacity(focused ? 0.06 : 0.04), in: .rect(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(focused ? AnyShapeStyle(accent.opacity(0.55)) : AnyShapeStyle(.primary.opacity(0.06)),
                              lineWidth: 1)
        }
        .animation(.easeOut(duration: 0.15), value: focused)
        .onTapGesture { focused = true }
        .onReceive(NotificationCenter.default.publisher(for: .focusComposer)) { _ in focused = true }
    }

    private func submit() {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        onSubmit(title)
        text = ""
        focused = true
    }
}
