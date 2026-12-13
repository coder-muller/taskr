import SwiftUI

/// Popover for a list's color and symbol. Changes apply live.
struct ListStylePicker: View {
    @Environment(Store.self) private var store
    let listID: TodoList.ID

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 6)

    var body: some View {
        if let i = store.index(of: listID) {
            let list = store.lists[i]
            VStack(spacing: 14) {
                HStack(spacing: 0) {
                    ForEach(ListColor.allCases) { color in
                        Swatch(color: color, isSelected: list.color == color) {
                            store.setColor(color, of: listID)
                        }
                    }
                }

                LazyVGrid(columns: Self.columns, spacing: 4) {
                    ForEach(ListSymbol.all, id: \.self) { symbol in
                        SymbolCell(symbol: symbol, tint: list.color.color, isSelected: list.symbol == symbol) {
                            store.setSymbol(symbol, of: listID)
                        }
                    }
                }
            }
            .padding(14)
            .frame(width: 280)
        }
    }
}

private struct Swatch: View {
    let color: ListColor
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(color.color.gradient)
                .frame(width: 22, height: 22)
                .overlay {
                    Circle()
                        .strokeBorder(color.color, lineWidth: 2)
                        .padding(-4)
                        .opacity(isSelected ? 1 : 0)
                        .scaleEffect(isSelected ? 1 : 0.8)
                }
                .frame(width: 28, height: 28)
                .contentShape(.rect)
                .animation(.snappy(duration: 0.18), value: isSelected)
        }
        .buttonStyle(PressableStyle(scale: 0.88))
        .help(color.title)
        .accessibilityLabel(color.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SymbolCell: View {
    let symbol: String
    let tint: Color
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? tint : .primary.opacity(0.75))
                .frame(width: 34, height: 34)
                .background(background, in: .rect(cornerRadius: 8, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle(scale: 0.92))
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeOut(duration: 0.12), value: isSelected)
        .accessibilityLabel(symbol)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return tint.opacity(0.18) }
        return .primary.opacity(hovering ? 0.08 : 0)
    }
}
