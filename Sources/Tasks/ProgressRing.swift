import SwiftUI

struct ProgressRing: View {
    @Environment(\.zoom) private var zoom
    @Environment(\.colorScheme) private var scheme
    let done: Int
    let total: Int
    let color: Color

    private var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: Theme.glow(color, scheme), radius: 4)
        }
        .frame(width: 26 * zoom, height: 26 * zoom)
        .animation(.smooth(duration: 0.4), value: progress)
        .accessibilityLabel("\(done) of \(total) done")
    }
}
