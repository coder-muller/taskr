import SwiftUI

/// The app icon drawn live: graphite squircle with a glowing check that can draw itself in.
struct GraphiteMark: View {
    var size: CGFloat = 128
    var progress: CGFloat = 1

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
            .fill(LinearGradient(colors: [Theme.rgb(0x2A2B30), Theme.rgb(0x0E0F12)], startPoint: .top, endPoint: .bottom))
            .overlay {
                RadialGradient(colors: [Theme.rgb(0x5B8CFF).opacity(0.35), .clear], center: .center,
                               startRadius: 0, endRadius: size * 0.46)
                    .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: max(1, size * 0.004))
            }
            .overlay {
                CheckStroke()
                    .trim(from: 0, to: progress)
                    .stroke(LinearGradient(colors: [.white, Theme.rgb(0xA8C4FF)], startPoint: .topTrailing, endPoint: .bottomLeading),
                            style: StrokeStyle(lineWidth: size * 0.078, lineCap: .round, lineJoin: .round))
                    .frame(width: size * 0.46, height: size * 0.35)
                    .shadow(color: Theme.rgb(0x5B8CFF).opacity(0.8), radius: size * 0.05)
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.3), radius: size * 0.1, y: size * 0.05)
    }
}
