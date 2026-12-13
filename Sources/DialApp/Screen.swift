import AppKit
import DialCore
import SwiftUI

/// The recessed screen: the shelf with its big settings, the grind strip, then every other bag.
struct ScreenView: View {
    let sort: Int
    private var model = Model.shared

    init(sort: Int) { self.sort = sort }

    var body: some View {
        Group {
            if model.bags.isEmpty {
                VStack(spacing: 14) {
                    Text("NO BAGS YET").font(.mono(15)).tracking(2).foregroundStyle(Theme.screenText)
                    Text("Press NEW BAG and paste a link to the coffee you're opening.")
                        .font(.mono(11)).foregroundStyle(Theme.screenDim)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    if !model.shelf.isEmpty { shelf }
                    GrindStrip().frame(height: 46).padding(.horizontal, 18).padding(.vertical, 6)
                    Theme.segOff.frame(height: 1)
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 0) {
                            ForEach(model.sorted(sort)) { Row(bag: $0) }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .screen()
    }

    private var shelf: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ON THE SHELF").font(.mono(10)).tracking(2).foregroundStyle(Theme.screenDim).padding(.leading, 10)
            ForEach(model.shelf) { ShelfCard(bag: $0) }
        }
        .padding(EdgeInsets(top: 12, leading: 8, bottom: 4, trailing: 8))
    }
}

/// A bag in the hopper. Its setting is the largest thing in the window.
struct ShelfCard: View {
    let bag: Bag
    private var model = Model.shared

    init(bag: Bag) { self.bag = bag }

    var body: some View {
        let s = bag.grind == nil ? model.suggestion(for: bag) : nil
        let selected = model.selection == bag.id
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(bag.coffee).font(.mono(15)).foregroundStyle(Theme.screenText).lineLimit(1)
                Text(bag.facts + (bag.tasting.map { " · \($0)" } ?? ""))
                    .font(.mono(11)).foregroundStyle(Theme.screenDim).lineLimit(2)
                if let s {
                    Text(s.reason + ".").font(.mono(11)).foregroundStyle(Theme.screenDim).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !bag.notes.isEmpty || selected {
                    NotesField(bag: bag, editable: selected)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(model.setting(for: bag).map(formatGrind) ?? "–")
                    .font(.mono(40)).foregroundStyle(Theme.accent)
                    .accessibilityLabel("Grind \(model.setting(for: bag).map(formatGrind) ?? "unknown")")
                Text(status(s)).font(.mono(10)).tracking(1.5).foregroundStyle(s?.confidence == .low ? Theme.screenText : Theme.screenDim)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 4).fill(selected ? Theme.row : .clear))
        .contentShape(Rectangle())
        .onTapGesture { model.selection = bag.id }
        .contextMenu { BagMenu(bag: bag) }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.selection = bag.id }
    }

    private func status(_ s: Suggestion?) -> String {
        guard bag.grind == nil else { return "DIALED" }
        switch s?.confidence {
        case .high: return "START HERE"
        case .medium: return "START NEAR HERE"
        case .low: return "A GUESS"
        case nil: return "NOT DIALED"
        }
    }
}

/// Every setting on one line, so a new bag lands among its neighbors.
struct GrindStrip: View {
    private var model = Model.shared

    var body: some View {
        let range = model.scale
        GeometryReader { geo in
            let w = geo.size.width
            let x = { (g: Double) in CGFloat((g - range.lowerBound) / (range.upperBound - range.lowerBound)) * w }
            ZStack(alignment: .topLeading) {
                Theme.segOff.frame(width: w, height: 1).offset(y: 17)
                ForEach(Array(stride(from: range.lowerBound, through: range.upperBound, by: 1)), id: \.self) { g in
                    Theme.segOff.frame(width: 1, height: 7).offset(x: x(g), y: 14)
                    Text(String(Int(g))).font(.mono(9)).foregroundStyle(Theme.screenDim)
                        .frame(width: 24).offset(x: x(g) - 12, y: 26)
                }
                ForEach(model.bags.filter { model.setting(for: $0) != nil }) { bag in
                    dot(bag).position(x: x(model.setting(for: bag)!), y: 17.5)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Grind settings of every bag")
    }

    /// Grey for the log, orange for the shelf, a ring for a suggestion not yet dialed.
    @ViewBuilder private func dot(_ bag: Bag) -> some View {
        let selected = model.selection == bag.id
        let size: CGFloat = bag.onShelf ? 10 : 7
        ZStack {
            if bag.grind == nil {
                Circle().strokeBorder(Theme.accent, lineWidth: 1.5).frame(width: size, height: size)
            } else {
                Circle().fill(bag.onShelf ? Theme.accent : Theme.segLit).frame(width: size, height: size)
            }
            if selected { Circle().strokeBorder(Theme.screenText, lineWidth: 1).frame(width: size + 6, height: size + 6) }
        }
        .frame(width: 18, height: 18)
        .contentShape(Circle())
        .help("\(bag.coffee)  \(formatGrind(model.setting(for: bag)!))")
        .onTapGesture { model.selection = bag.id }
    }
}

/// One bag in the log. The selected one opens its comment for editing.
struct Row: View {
    let bag: Bag
    private var model = Model.shared

    init(bag: Bag) { self.bag = bag }

    var body: some View {
        let selected = model.selection == bag.id
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                RatingDots(rating: bag.rating)
                Text(bag.coffee).font(.mono(12)).foregroundStyle(Theme.screenText).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(bag.facts).font(.mono(11)).foregroundStyle(Theme.screenDim).lineLimit(1)
                    .frame(width: 230, alignment: .leading)
                Text(setting).font(.mono(12)).foregroundStyle(bag.grind == nil ? Theme.screenDim : Theme.screenText)
                    .frame(width: 44, alignment: .trailing)
            }
            .frame(height: 22)
            if selected {
                NotesField(bag: bag, editable: true).padding(.leading, 51).padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 4).fill(selected ? Theme.row : .clear))
        .contentShape(Rectangle())
        .help(bag.notes)
        .onTapGesture { model.selection = bag.id }
        .contextMenu { BagMenu(bag: bag) }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.selection = bag.id }
    }

    private var setting: String {
        if let g = bag.grind { return formatGrind(g) }
        return model.suggestion(for: bag).map { formatGrind($0.grind) + "?" } ?? "–"
    }
}

/// The comment, editable in place. Return or leaving the field saves it.
struct NotesField: View {
    let bag: Bag
    let editable: Bool
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if editable {
                TextField("", text: $text, prompt: Text("How does it taste?").foregroundStyle(Theme.screenDim))
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(save)
                    .onChange(of: focused) { if !focused { save() } }
            } else {
                Text(bag.notes)
            }
        }
        .font(.mono(11)).foregroundStyle(Theme.screenText)
        .onAppear { text = bag.notes }
        .onChange(of: bag.notes) { text = bag.notes }
        .onDisappear(perform: save)
    }

    private func save() {
        guard editable, text != bag.notes else { return }
        let t = text
        Model.shared.change(bag.id) { $0.notes = t }
    }
}

/// Right-click actions for a bag.
struct BagMenu: View {
    let bag: Bag

    var body: some View {
        Button(bag.onShelf ? "Take Off the Shelf" : "Put on the Shelf") {
            Model.shared.change(bag.id) { $0.onShelf.toggle() }
        }
        if let link = bag.url.flatMap(URL.init(string:)) {
            Button("Open Roaster's Page") { NSWorkspace.shared.open(link) }
        }
        Divider()
        Button("Delete \(bag.coffee)") {
            let alert = NSAlert()
            alert.messageText = "Delete \(bag.coffee)?"
            alert.informativeText = "Its grind setting, rating and comment go with it."
            alert.addButton(withTitle: "Delete")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn { Model.shared.delete(bag.id) }
        }
    }
}
