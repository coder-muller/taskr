import SwiftUI

/// A list's mark: its color as a gradient disc with the white symbol on top.
struct ListIcon: View {
    let color: ListColor
    var symbol: String = ListSymbol.default
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.color.gradient, in: .circle)
    }
}
