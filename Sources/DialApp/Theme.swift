import AppKit
import SwiftUI

// hardware-ui quiet form, after Dodo: one typeface, warm greys, space instead of lines.
// Orange means the setting to dial now, so it colors only the shelf's grind numbers.

enum Theme {
    static let body = dyn(0xF3F3F1, 0x2E2E2C)
    static let ink = dyn(0x222220, 0xDEDDD7)
    static let soft = dyn(0x62625E, 0xA6A59E)
    /// Empty rating dots.
    static let mark = dyn(0xB4B4AE, 0x7E7D77)
    /// The opened bag.
    static let sel = dyn(0xE7E7E3, 0x393936)
    static let key = dyn(0xFFFFFF, 0x3E3E3B)
    static let edge = dyn(0xDDDDD9, 0x4A4A46)
    static let now = dyn(0xEC5B13, 0xF4793A)

    /// Text starts this far in. The opened bag reaches 12 further out.
    static let margin: CGFloat = 36

    /// Akkurat is a paid font, so the repo can't carry it. Macs without it get the system font.
    static let akkurat = ["Akkurat-Regular", "Akkurat-Bold"].allSatisfy { NSFont(name: $0, size: 12) != nil }

    /// Both fonts have digits of one width, so settings line up.
    static func font(_ size: CGFloat, bold: Bool = false) -> Font {
        let ns = akkurat ? NSFont(name: bold ? "Akkurat-Bold" : "Akkurat-Regular", size: size) : nil
        return Font(ns ?? .monospacedDigitSystemFont(ofSize: size, weight: bold ? .semibold : .regular))
    }

    /// Akkurat sits high in its line box. Text drops 20% of its size, a field 10%.
    static func drop(_ size: CGFloat) -> CGFloat { akkurat ? size * 0.2 : 0 }

    /// Akkurat needs tightening above 16 pt, which the system font does by itself.
    static func kern(_ size: CGFloat) -> CGFloat { akkurat && size > 16 ? -size * 0.018 : 0 }

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { a in rgb(a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light) })
    }

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Text {
    /// Akkurat at a size, lowered to center its capitals, and tightened when large.
    func sans(_ size: CGFloat, bold: Bool = false) -> Text {
        var t = font(Theme.font(size, bold: bold)).baselineOffset(-Theme.drop(size))
        if Theme.kern(size) != 0 { t = t.kerning(Theme.kern(size)) }
        return t
    }
}

/// A plain button: 28 pt, 6 pt radius, a hairline edge, none highlighted.
struct Key: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).sans(13).foregroundStyle(Theme.ink)
                .fixedSize()
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.key))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.edge))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/// Five dots for a 1 to 5 rating. When `rate` is set, a click sets the rating and a click on the current one clears it.
struct RatingDots: View {
    let rating: Int?
    var size: CGFloat = 6
    var rate: ((Int?) -> Void)?

    var body: some View {
        HStack(spacing: size * 0.7) {
            ForEach(1...5, id: \.self) { i in
                let lit = i <= (rating ?? 0)
                Circle().fill(lit ? Theme.ink : Theme.mark).frame(width: size, height: size)
                    .padding(rate == nil ? 0 : 4)
                    .contentShape(Rectangle())
                    .onTapGesture { rate?(rating == i ? nil : i) }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(rating.map { "Rated \($0) of 5" } ?? "Not rated")
        .accessibilityAdjustableAction { dir in
            guard let rate else { return }
            let r = rating ?? 0
            rate(dir == .increment ? min(r + 1, 5) : r > 1 ? r - 1 : nil)
        }
    }
}

/// A scroll bar without the system's white track. Goes behind a ScrollView's content.
struct QuietScroller: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Finder() }
    func updateNSView(_ v: NSView, context: Context) {}

    private final class Finder: NSView {
        override func viewDidMoveToWindow() {
            guard let scroll = enclosingScrollView, !(scroll.verticalScroller is Scroller) else { return }
            scroll.verticalScroller = Scroller()
            scroll.verticalScroller?.alphaValue = 0.5
        }
    }

    private final class Scroller: NSScroller {
        override class var isCompatibleWithOverlayScrollers: Bool { true }
        override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {}
    }
}
