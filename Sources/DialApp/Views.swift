import AppKit
import DialCore
import SwiftUI

/// The shelf first, large, with the setting to dial now. Every other bag below it.
struct MainWindow: View {
    @Bindable private var model = Model.shared
    @AppStorage("sort") private var sort = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Spacer()
                if let f = model.failure {
                    Text(f).sans(13).foregroundStyle(Theme.ink).help("The log is at \(Store.url.path).")
                }
                Key(title: "New bag") { model.adding = true }.help("⌘N")
            }
            .padding(.horizontal, 16)
            .frame(height: 52)

            if model.bags.isEmpty { empty } else { log }
        }
        .frame(minWidth: 640, maxWidth: .infinity, minHeight: 460, maxHeight: .infinity)
        .background(Theme.body)
        .ignoresSafeArea()
        .sheet(isPresented: $model.adding) { NewBagPanel() }
        .background {
            Button("") { model.selection = nil }.keyboardShortcut(.cancelAction).hidden()
        }
    }

    private var log: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !model.shelf.isEmpty {
                    Text("On the shelf").sans(13).foregroundStyle(Theme.soft).padding(.horizontal, Theme.margin)
                    ForEach(model.shelf) { BagView(bag: $0, onShelf: true) }
                }
                HStack {
                    Text("Earlier bags").sans(13).foregroundStyle(Theme.soft)
                    Spacer()
                    SortMenu(sort: $sort)
                }
                .padding(.horizontal, Theme.margin)
                .padding(.top, model.shelf.isEmpty ? 0 : 32)
                .padding(.bottom, 4)
                ForEach(model.sorted(sort)) { BagView(bag: $0, onShelf: false) }
            }
            .padding(.bottom, 28)
            .background(QuietScroller())
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No bags yet").sans(26).foregroundStyle(Theme.ink)
            Text("Press New bag and paste a link to the coffee you're opening.").sans(15).foregroundStyle(Theme.soft)
        }
        .padding(.horizontal, Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct SortMenu: View {
    @Binding var sort: Int
    private let names = ["grind", "rating", "newest"]

    var body: some View {
        Menu {
            ForEach(names.indices, id: \.self) { i in
                Button("By \(names[i])") { sort = i }
            }
        } label: {
            HStack(spacing: 4) {
                Text("By \(names[min(sort, 2)])").sans(13)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).accessibilityHidden(true)
            }
            .foregroundStyle(Theme.soft)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Sort")
    }
}

/// One bag. On the shelf it is large, with its setting in orange. A click opens it in place.
struct BagView: View {
    let bag: Bag
    let onShelf: Bool
    private var model = Model.shared

    init(bag: Bag, onShelf: Bool) {
        self.bag = bag
        self.onShelf = onShelf
    }

    var body: some View {
        let open = model.selection == bag.id
        VStack(alignment: .leading, spacing: 0) {
            Group { if onShelf { shelfHeader } else { rowHeader } }
                .contentShape(Rectangle())
                .onTapGesture { model.selection = open ? nil : bag.id }
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { model.selection = open ? nil : bag.id }
            if open { BagDetails(bag: bag, showFacts: !onShelf).padding(.bottom, 14) }
        }
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(open ? Theme.sel : .clear))
        .padding(.horizontal, Theme.margin - 12)
        .contextMenu { BagMenu(bag: bag) }
    }

    private var shelfHeader: some View {
        let s = bag.grind == nil ? model.suggestion(for: bag) : nil
        return HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text(bag.coffee).sans(22).foregroundStyle(Theme.ink).lineLimit(1)
                Text(bag.facts).sans(13).foregroundStyle(Theme.soft).lineLimit(1)
                if let t = bag.tasting { Text(t).sans(13).foregroundStyle(Theme.soft).lineLimit(2) }
                if let s { reason(s).sans(13).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(model.setting(for: bag).map(formatGrind) ?? "–").sans(44).foregroundStyle(Theme.now)
                    .accessibilityLabel("Grind \(model.setting(for: bag).map(formatGrind) ?? "unknown")")
                Text(bag.grind != nil ? "Dialed" : s == nil ? "Not dialed" : "Suggested").sans(12).foregroundStyle(Theme.soft)
            }
        }
        .padding(.vertical, 14)
    }

    /// "A guess" reads as a warning, so it is ink where the rest is grey.
    private func reason(_ s: Suggestion) -> Text {
        let lead = s.confidence == .low
            ? Text("A guess. ").foregroundStyle(Theme.ink)
            : Text(s.confidence == .high ? "Start here. " : "Start near here. ").foregroundStyle(Theme.soft)
        return Text("\(lead)\(Text(s.reason + ".").foregroundStyle(Theme.soft))")
    }

    private var rowHeader: some View {
        HStack(spacing: 16) {
            Text(bag.coffee).sans(15).foregroundStyle(Theme.ink).lineLimit(1)
                .frame(width: 290, alignment: .leading)
            Text(bag.tasting ?? bag.facts).sans(13).foregroundStyle(Theme.soft).lineLimit(1)
            Spacer(minLength: 8)
            RatingDots(rating: bag.rating)
            Text(setting).sans(15).foregroundStyle(bag.grind == nil ? Theme.soft : Theme.ink)
                .frame(width: 40, alignment: .trailing)
        }
        .frame(height: 34)
    }

    private var setting: String {
        if let g = bag.grind { return formatGrind(g) }
        return model.suggestion(for: bag).map { formatGrind($0.grind) } ?? "–"
    }
}

/// An opened bag reads as facts: a grey label and an ink value on each line.
struct BagDetails: View {
    let bag: Bag
    let showFacts: Bool
    private var model = Model.shared

    init(bag: Bag, showFacts: Bool) {
        self.bag = bag
        self.showFacts = showFacts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showFacts {
                line("Coffee") { Text(bag.facts + (bag.variety.map { " · \($0)" } ?? "")).sans(15).foregroundStyle(Theme.ink) }
            }
            line("Grind") { GrindField(bag: bag) }
            line("Rating") {
                RatingDots(rating: bag.rating, size: 8) { r in model.change(bag.id) { $0.rating = r } }
                    .padding(.leading, -4)
            }
            line("Notes") { NotesField(bag: bag) }
            HStack(spacing: 8) {
                Key(title: bag.onShelf ? "Take off the shelf" : "Put on the shelf") {
                    model.change(bag.id) { $0.onShelf.toggle() }
                }
                if let link = bag.url.flatMap(URL.init(string:)) {
                    Key(title: "Roaster's page") { NSWorkspace.shared.open(link) }
                }
                Spacer()
                Key(title: "Delete") { confirmDelete(bag) }
            }
            .padding(.top, 6)
        }
        .padding(.top, 2)
    }

    private func line<V: View>(_ label: String, @ViewBuilder value: () -> V) -> some View {
        HStack(alignment: .center, spacing: 0) {
            Text(label).sans(13).foregroundStyle(Theme.soft).frame(width: 64, alignment: .leading)
            value()
            Spacer(minLength: 0)
        }
        .frame(minHeight: 28)
    }
}

/// A field shows a box only while it has the caret.
struct FieldBox: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 6)
            .frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(active ? Theme.key : .clear))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(active ? Theme.edge : .clear))
            .padding(.leading, -6)
    }
}

/// The dialed-in setting. Return saves; ↑ and ↓ step by a tenth; an empty field goes back to the suggestion.
struct GrindField: View {
    let bag: Bag
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Theme.soft))
            .textFieldStyle(.plain)
            .font(Theme.font(15))
            .foregroundStyle(Theme.ink)
            .offset(y: Theme.drop(15) / 2)
            .frame(width: 44)
            .focused($focused)
            .modifier(FieldBox(active: focused))
            .onSubmit(save)
            .onChange(of: focused) { if !focused { save() } }
            .onKeyPress(.upArrow) { step(0.1) }
            .onKeyPress(.downArrow) { step(-0.1) }
            .onAppear { text = bag.grind.map(formatGrind) ?? "" }
            .onChange(of: bag.grind) { text = bag.grind.map(formatGrind) ?? "" }
            .help("Return saves. ↑ and ↓ step by 0.1. Clear it to go back to the suggestion.")
            .accessibilityLabel("Grind")
    }

    private var placeholder: String { Model.shared.suggestion(for: bag).map { formatGrind($0.grind) } ?? "–" }

    private func step(_ by: Double) -> KeyPress.Result {
        let base = Double(text.replacingOccurrences(of: ",", with: ".")) ?? Model.shared.setting(for: bag) ?? 8
        text = formatGrind(((base + by) * 10).rounded() / 10)
        save()
        return .handled
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let g = t.isEmpty ? nil : Double(t).map { ($0 * 10).rounded() / 10 }
        guard t.isEmpty || g != nil else { text = bag.grind.map(formatGrind) ?? ""; return }
        guard g != bag.grind else { return }
        Model.shared.change(bag.id) { $0.grind = g }
    }
}

/// The comment. Return or leaving the field saves it.
struct NotesField: View {
    let bag: Bag
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text("How does it taste?").foregroundStyle(Theme.soft))
            .textFieldStyle(.plain)
            .font(Theme.font(15))
            .foregroundStyle(Theme.ink)
            .offset(y: Theme.drop(15) / 2)
            .focused($focused)
            .modifier(FieldBox(active: focused))
            .onSubmit(save)
            .onChange(of: focused) { if !focused { save() } }
            .onAppear { text = bag.notes }
            .onChange(of: bag.notes) { text = bag.notes }
            .onDisappear(perform: save)
            .accessibilityLabel("Notes")
    }

    private func save() {
        guard text != bag.notes else { return }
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
        Button("Delete \(bag.coffee)…") { confirmDelete(bag) }
    }
}

@MainActor func confirmDelete(_ bag: Bag) {
    let alert = NSAlert()
    alert.messageText = "Delete \(bag.coffee)?"
    alert.informativeText = "Its grind setting, rating and notes go with it."
    alert.addButton(withTitle: "Delete")
    alert.addButton(withTitle: "Cancel")
    if alert.runModal() == .alertFirstButtonReturn { Model.shared.delete(bag.id) }
}
