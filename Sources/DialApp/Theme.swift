import AppKit
import SwiftUI

// hardware-ui device form: a cream faceplate, a dark recessed screen, and
// signal orange for grind settings and the active position, nothing else.

enum Theme {
    static let face = dyn(0xE3E0CC, 0x2B2B2A)
    static let groove = dyn(0xC9C5B0, 0x444442)
    static let ink = dyn(0x1B1B1A, 0xECEAE4)
    /// Darker than the stock dim, since cream gives the stock value only 3.9:1.
    static let dim = dyn(0x615E57, 0x9A978F)
    static let screen = dyn(0x1A1B1D, 0x17181A)
    static let edge = dyn(0x9C9890, 0x0E0E0F)
    static let off = dyn(0xA29E8E, 0x6B6964)

    static let screenText = fixed(0xE6E4DE)
    static let screenDim = fixed(0x828488)
    static let segOff = fixed(0x2C2E32)
    static let segLit = fixed(0x9A9DA3)
    static let row = fixed(0x26282B)
    static let accent = fixed(0xFF6A1F)
    static let onAccent = fixed(0x1B1B1A)
    static let error = fixed(0xFF5C7A)

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { a in
            rgb(a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }

    private static func fixed(_ hex: UInt32) -> Color { Color(nsColor: rgb(hex)) }

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Font {
    /// The faceplate's printed type.
    static func din(_ size: CGFloat) -> Font { .custom("DINAlternate-Bold", size: size) }
    /// Data on the screen.
    static func mono(_ size: CGFloat) -> Font { .system(size: size, design: .monospaced) }
}

extension Text {
    /// A label printed on the faceplate.
    func printed(_ size: CGFloat = 10, _ tracking: CGFloat = 1.4) -> some View {
        font(.din(size)).tracking(tracking).foregroundStyle(Theme.dim).lineLimit(1)
    }
}

/// A rounded dark screen with a 1 pt rim.
struct ScreenFrame: ViewModifier {
    var radius: CGFloat = 6
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius).fill(Theme.screen))
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Theme.edge))
    }
}

extension View {
    func screen(_ radius: CGFloat = 6) -> some View { modifier(ScreenFrame(radius: radius)) }
}
