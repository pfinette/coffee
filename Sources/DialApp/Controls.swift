import DialCore
import SwiftUI

/// A control with its label printed under it. Every label sits on one baseline.
struct Control<Content: View>: View {
    var label = ""
    var top: CGFloat = 0
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content.padding(.top, top)
            Spacer(minLength: 0)
            Text(label).printed().frame(height: 14)
        }
        .frame(height: 76)
    }
}

/// Segments outlined in ink, each carrying its option. The chosen one lights up.
/// Clicking the lit segment clears it when `clearable` is set.
struct PositionSwitch: View {
    let options: [String]
    @Binding var selected: Int?
    var segment: CGFloat = 56
    var clearable = false
    var enabled = true
    let name: String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                let on = i == selected
                if i > 0 { (enabled ? Theme.ink : Theme.off).frame(width: 1, height: 22) }
                Button { selected = on && clearable ? nil : i } label: {
                    Text(option).font(.din(11)).tracking(1)
                        .foregroundStyle(on ? Theme.onAccent : enabled ? Theme.ink : Theme.off)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 2).fill(on ? Theme.accent : .clear))
                        .padding(2)
                        .frame(width: segment, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
                .disabled(!enabled)
                .accessibilityLabel(option)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(1)
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(enabled ? Theme.ink : Theme.off, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// The GRIND knob: drag up or down, arrow keys in tenths when focused, double-click resets.
struct Knob: View {
    let value: Double?
    let range: ClosedRange<Double>
    let enabled: Bool
    let set: (Double) -> Void
    let reset: () -> Void
    @State private var dragging: Double?
    @State private var last: CGFloat = 0
    @FocusState private var focused: Bool

    private var shown: Double? { dragging ?? value }

    var body: some View {
        VStack(spacing: 2) {
            Canvas { ctx, size in draw(ctx, size) }
                .frame(width: 42, height: 42)
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        guard enabled else { return }
                        let start = dragging ?? value ?? range.lowerBound
                        dragging = clamp(start - Double(g.translation.height - last) * 0.04)
                        last = g.translation.height
                    }
                    .onEnded { _ in
                        if let d = dragging { set(round(d)) }
                        dragging = nil
                        last = 0
                    })
                .simultaneousGesture(TapGesture(count: 2).onEnded { if enabled { reset() } })
                .focusable(enabled, interactions: .activate)
                .focusEffectDisabled()
                .focused($focused)
                .overlay { if focused { Circle().stroke(Theme.accent, lineWidth: 1.5).frame(width: 45, height: 45) } }
                .onKeyPress(keys: [.upArrow, .rightArrow]) { _ in nudge(0.1) }
                .onKeyPress(keys: [.downArrow, .leftArrow]) { _ in nudge(-0.1) }
            Text(shown.map(formatGrind) ?? "–").font(.mono(12)).foregroundStyle(enabled ? Theme.ink : Theme.off)
        }
        .help("Turn to set the grind for the selected bag. Drag up or down, or use the arrow keys. Double-click goes back to the suggestion.")
        .accessibilityRepresentation {
            Slider(value: Binding(get: { value ?? range.lowerBound }, set: { set(round($0)) }), in: range, step: 0.1) { Text("Grind") }
        }
    }

    private func nudge(_ step: Double) -> KeyPress.Result {
        guard enabled, let v = value else { return .ignored }
        set(round(clamp(v + step)))
        return .handled
    }

    private func clamp(_ v: Double) -> Double { min(max(v, range.lowerBound), range.upperBound) }
    private func round(_ v: Double) -> Double { (v * 10).rounded() / 10 }

    /// A 270° sweep with the gap at the bottom, as on a hardware pot.
    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let r = size.width / 2 - 2
        let t = shown.map { ($0 - range.lowerBound) / (range.upperBound - range.lowerBound) } ?? 0
        let start = Angle.radians(.pi * 0.75), sweep = Double.pi * 1.5
        func arc(_ to: Double) -> Path {
            Path { p in p.addArc(center: c, radius: r, startAngle: start, endAngle: .radians(start.radians + sweep * to), clockwise: false) }
        }
        ctx.stroke(arc(1), with: .color(Theme.groove), lineWidth: 3)
        if enabled, shown != nil, t > 0 { ctx.stroke(arc(t), with: .color(Theme.accent), lineWidth: 3) }
        let body = r - 6
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - body, y: c.y - body, width: body * 2, height: body * 2)),
                 with: .color(enabled ? Theme.ink : Theme.off))
        let a = start.radians + sweep * t
        let d = CGPoint(x: cos(a), y: sin(a))
        var pointer = Path()
        pointer.move(to: CGPoint(x: c.x + 0.3 * body * d.x, y: c.y + 0.3 * body * d.y))
        pointer.addLine(to: CGPoint(x: c.x + (body - 2.5) * d.x, y: c.y + (body - 2.5) * d.y))
        ctx.stroke(pointer, with: .color(Theme.face), lineWidth: 2.5)
    }
}

/// `OFF` and `ON` printed either side of a small pill.
struct ToggleSwitch: View {
    let on: Bool
    let enabled: Bool
    let flip: () -> Void

    var body: some View {
        let ink = enabled ? Theme.ink : Theme.off
        HStack(spacing: 6) {
            Text("OFF").font(.din(10)).tracking(1).foregroundStyle(!on && enabled ? Theme.ink : Theme.off)
            Button(action: flip) {
                ZStack(alignment: on ? .trailing : .leading) {
                    Capsule().fill(Theme.groove)
                    Capsule().strokeBorder(ink, lineWidth: 1)
                    Circle().fill(ink).frame(width: 12, height: 12).padding(.horizontal, 3)
                }
                .frame(width: 36, height: 18)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .disabled(!enabled)
            Text("ON").font(.din(10)).tracking(1).foregroundStyle(on && enabled ? Theme.ink : Theme.off)
        }
        .accessibilityElement()
        .accessibilityLabel("On the shelf")
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { flip() }
    }
}

/// A square hardware key with its legend printed on it. `lit` fills it like a record key.
struct HardwareKey: View {
    let legend: String
    var lit = false
    var enabled = true
    var width: CGFloat = 76
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text(legend) }
            .buttonStyle(KeyStyle(enabled: enabled, lit: lit, width: width))
            .focusEffectDisabled()
            .disabled(!enabled)
    }
}

private struct KeyStyle: ButtonStyle {
    let enabled: Bool
    let lit: Bool
    let width: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let ink = enabled ? Theme.ink : Theme.off
        let fill: Color = configuration.isPressed ? Theme.groove : lit && enabled ? Theme.accent : .clear
        return configuration.label
            .font(.din(11)).tracking(1.2).foregroundStyle(lit && enabled ? Theme.onAccent : ink)
            .frame(width: width, height: 24)
            .background(RoundedRectangle(cornerRadius: 3).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(ink, lineWidth: 1))
            .contentShape(Rectangle())
    }
}

/// A small dark box with uppercase mono words.
struct LCD: View {
    let text: String
    var color = Theme.screenText

    var body: some View {
        Text(text).font(.mono(11)).tracking(1).foregroundStyle(color).lineLimit(1)
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 3).fill(Theme.screen))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.edge))
    }
}

/// Five small lamps for a 1 to 5 rating.
struct RatingDots: View {
    let rating: Int?

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { i in
                Circle().fill(i <= (rating ?? 0) ? Theme.segLit : Theme.segOff).frame(width: 5, height: 5)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(rating.map { "Rated \($0) of 5" } ?? "Not rated")
    }
}
