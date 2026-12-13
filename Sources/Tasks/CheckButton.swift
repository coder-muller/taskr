import SwiftUI

/// A round check box that fills with the list color and draws a check when done.
struct CheckButton: View {
    let isOn: Bool
    var color: Color = Theme.accent
    var size: CGFloat = 18
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(.secondary.opacity(hovering ? 0.8 : 0.45), lineWidth: 1.5)
                    .opacity(isOn ? 0 : 1)
                Circle()
                    .fill(color)
                    .scaleEffect(isOn ? 1 : 0.4)
                    .opacity(isOn ? 1 : 0)
                    .shadow(color: isOn ? Theme.glow(color, scheme) : .clear, radius: 5)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .heavy))
                    .foregroundStyle(.white)
                    .scaleEffect(isOn ? 1 : 0.5)
                    .opacity(isOn ? 1 : 0)
            }
            .frame(width: size, height: size)
            .contentShape(.circle)
            // A small target can take a little bounce; it settles fast.
            .animation(.spring(duration: 0.3, bounce: 0.3), value: isOn)
            .animation(.easeOut(duration: 0.12), value: hovering)
        }
        .buttonStyle(PressableStyle(scale: 0.88))
        .onHover { hovering = $0 }
        .accessibilityLabel(isOn ? "Mark as open" : "Mark as done")
    }
}
