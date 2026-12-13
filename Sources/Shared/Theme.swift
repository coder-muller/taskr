import AppKit
import SwiftUI

/// One flat chrome color behind the sidebar, the toolbar and the gutter, and one raised
/// panel for the content. Two surfaces, no seams.
/// Graphite palette, taken from the app icon: near-black graphite surfaces with a cool
/// cast, and a periwinkle blue accent that glows a little in dark mode.
enum Theme {
    static func chrome(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? rgb(0x0E0F12) : rgb(0xF1F2F5)
    }

    static func panel(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? rgb(0x18191D) : .white
    }

    static func panelBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white.opacity(0.07) : rgb(0x0E0F12).opacity(0.07)
    }

    /// The app accent. Slightly deeper in light mode to keep contrast on white.
    static let accent = Color(light: rgb(0x3D6FF0), dark: rgb(0x5B8CFF))

    /// Glow behind checked boxes and the progress ring; nothing in light mode.
    static func glow(_ color: Color, _ scheme: ColorScheme) -> Color {
        scheme == .dark ? color.opacity(0.55) : .clear
    }

    static func rgb(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(dark) : NSColor(light)
        })
    }
}

// MARK: - Zoom

extension EnvironmentValues {
    /// Interface scale. 1 until the zoom controls arrive.
    @Entry var zoom: Double = 1
}

private struct ScaledFont: ViewModifier {
    @Environment(\.zoom) private var zoom
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.system(size: size * zoom, weight: weight))
    }
}

extension View {
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, weight: weight))
    }
}

// MARK: - Mark

nonisolated struct CheckStroke: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}
