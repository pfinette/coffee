import AppKit
import CoffeeCore
import SwiftUI

// hardware-ui quiet form, after Dodo: one typeface, warm greys, space instead of lines.
// Orange means the setting to dial now, so it colors only the shelf's grind numbers.

enum Theme {
    static let body = dyn(0xF3F3F1, 0x2E2E2C)
    static let ink = dyn(0x222220, 0xDEDDD7)
    static let soft = dyn(0x62625E, 0xA6A59E)
    /// A pass's dash and the dot between verdict and reasons.
    static let mark = dyn(0xB4B4AE, 0x7E7D77)
    /// The band for earlier bags, one step darker than the body.
    static let side = dyn(0xEBEBE7, 0x272725)
    /// An opened bag lifts one step lighter than what it sits on.
    static let lift = dyn(0xFBFBFA, 0x3A3A37)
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

/// A quiet action: a grey word that turns ink under the pointer.
struct Action: View {
    let title: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(title).sans(13).foregroundStyle(hover ? Theme.ink : Theme.soft).fixedSize().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hover = $0 }
    }
}

/// A bag's verdict as one grey mark: a dash for a pass, a dot for again, a star for a standout.
struct VerdictMark: View {
    let bag: Bag

    var body: some View {
        Group {
            switch bag.verdict {
            case .pass: Image(systemName: "minus").foregroundStyle(Theme.mark)
            case .again: Image(systemName: "circle.fill").font(.system(size: 6)).foregroundStyle(Theme.soft)
            case .standout: Image(systemName: "star.fill").foregroundStyle(Theme.ink)
            case nil: Color.clear
            }
        }
        .font(.system(size: 10, weight: .semibold))
        .frame(width: 14)
        .accessibilityLabel(bag.verdictText ?? "Not rated")
    }
}

/// Pass, Again and Standout as quiet words. A pass adds its reasons. A click on a chosen word clears it.
struct VerdictPicker: View {
    let bag: Bag

    var body: some View {
        HStack(spacing: 14) {
            ForEach(Verdict.allCases, id: \.self) { v in
                Choice(title: v.label, chosen: bag.verdict == v) {
                    Model.shared.change(bag.id) { $0.rate($0.verdict == v ? nil : v) }
                }
            }
            if bag.verdict == .pass {
                Text("·").sans(13).foregroundStyle(Theme.mark)
                ForEach(Reason.allCases, id: \.self) { r in
                    Choice(title: r.label, chosen: bag.reasons?.contains(r) == true) {
                        Model.shared.change(bag.id) { $0.toggle(r) }
                    }
                }
            }
        }
    }
}

/// A quiet word that stays ink and bold while chosen.
struct Choice: View {
    let title: String
    let chosen: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(title).sans(13, bold: chosen).foregroundStyle(chosen || hover ? Theme.ink : Theme.soft)
                .fixedSize().contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hover = $0 }
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
