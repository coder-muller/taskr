import AppKit
import SwiftUI

enum Zoom {
    static let steps: [Double] = [0.85, 0.92, 1.0, 1.1, 1.2, 1.35, 1.5]
    static let key = "zoom"

    static var current: Double {
        let value = UserDefaults.standard.double(forKey: key)
        return value == 0 ? 1 : value
    }

    static func zoomIn() { set(steps.first { $0 > current + 0.001 } ?? current) }
    static func zoomOut() { set(steps.last { $0 < current - 0.001 } ?? current) }
    static func reset() { set(1) }

    private static func set(_ value: Double) {
        UserDefaults.standard.set(value, forKey: key)
    }

    /// ⌘= and ⌘+ both zoom in, like Safari. Handled before the menu so the
    /// unshifted key works on every keyboard layout.
    private static var monitor: Any?

    static func installKeyMonitor() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Only the keys that change a shortcut; Caps Lock and the keypad bit don't.
            let flags = event.modifierFlags.intersection([.command, .shift, .control, .option])
            guard flags == .command || flags == [.command, .shift],
                  let key = event.charactersIgnoringModifiers else { return event }
            switch key {
            case "=", "+": zoomIn()
            case "-", "_": zoomOut()
            case "0": reset()
            default: return event
            }
            return nil
        }
    }
}

extension EnvironmentValues {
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
