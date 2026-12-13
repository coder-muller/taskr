import SwiftUI

struct AppearanceCard: View {
    let mode: Appearance
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                preview
                    .frame(width: 128, height: 82)
                    .clipShape(.rect(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.12)),
                                          lineWidth: selected ? 3 : 1)
                            .padding(selected ? -3 : 0)
                    }
                Text(mode.title)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle(scale: 0.97))
        .animation(.easeOut(duration: 0.15), value: selected)
    }

    @ViewBuilder
    private var preview: some View {
        switch mode {
        case .light: MiniWindowPreview(scheme: .light)
        case .dark: MiniWindowPreview(scheme: .dark)
        case .system:
            HStack(spacing: 0) {
                MiniWindowPreview(scheme: .light).frame(width: 64, alignment: .leading).clipped()
                MiniWindowPreview(scheme: .dark).frame(width: 64, alignment: .trailing).clipped()
            }
        }
    }
}

/// A tiny drawing of the main window: chrome, sidebar rows and the raised panel.
private struct MiniWindowPreview: View {
    let scheme: ColorScheme

    var body: some View {
        let ink = scheme == .dark ? Color.white : Color.black
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach([Color.blue, .orange, .green], id: \.self) { color in
                    HStack(spacing: 3) {
                        Circle().fill(color).frame(width: 5, height: 5)
                        Capsule().fill(ink.opacity(0.25)).frame(width: 20, height: 3)
                    }
                }
            }
            .frame(width: 34, alignment: .leading)
            .padding(.top, 14)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(ink.opacity(0.55)).frame(width: 30, height: 4)
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 3) {
                        Circle().strokeBorder(ink.opacity(0.35), lineWidth: 1).frame(width: 5, height: 5)
                        Capsule().fill(ink.opacity(0.2)).frame(width: CGFloat([44, 34, 40][i]), height: 3)
                    }
                }
                Spacer()
            }
            .padding(7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.panel(scheme), in: .rect(cornerRadius: 4))
            .padding(.vertical, 8)
        }
        .padding(.leading, 6)
        .padding(.trailing, 6)
        .frame(width: 128, height: 82)
        .background(Theme.chrome(scheme))
    }
}
