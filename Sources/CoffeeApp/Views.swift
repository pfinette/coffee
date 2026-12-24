import AppKit
import CoffeeCore
import SwiftUI

/// The shelf on the window's ground, large, with the setting to dial now.
/// Every other bag sits below on a band one step darker.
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
            .background(Theme.body)

            if model.bags.isEmpty { empty } else { log }
        }
        .frame(minWidth: 720, maxWidth: .infinity, minHeight: 460, maxHeight: .infinity)
        .background(model.bags.isEmpty || model.shelf.isEmpty ? Theme.body : Theme.side)
        .ignoresSafeArea()
        .sheet(isPresented: $model.adding) { NewBagPanel() }
        .background {
            Button("") { model.selection = nil }.keyboardShortcut(.cancelAction).hidden()
        }
    }

    private var log: some View {
        // No scroll bar, so the shelf's ground reaches the window's edge.
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if !model.shelf.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(model.shelf) { ShelfBag(bag: $0) }
                    }
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.body)
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Earlier bags").sans(13).foregroundStyle(Theme.soft)
                        Spacer()
                        SortMenu(sort: $sort)
                    }
                    .padding(.horizontal, Theme.margin)
                    .frame(height: 44)
                    ForEach(model.sorted(sort)) { LogBag(bag: $0) }
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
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

/// An opened bag lifts one step lighter and reaches 12 pt past its text.
private struct Lifted: ViewModifier {
    let open: Bool
    var vertical: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .padding(.vertical, open ? vertical : 0)
            .padding(.horizontal, 12)
            .background(RoundedRectangle(cornerRadius: 8).fill(open ? Theme.lift : .clear))
            .padding(.horizontal, Theme.margin - 12)
    }
}

// MARK: - The shelf

/// A bag in the hopper. Its setting is the largest thing in the window, and opening it
/// turns that number into the field that changes it.
struct ShelfBag: View {
    let bag: Bag
    private var model = Model.shared

    init(bag: Bag) { self.bag = bag }

    var body: some View {
        let open = model.selection == bag.id
        let s = bag.grind == nil ? model.suggestion(for: bag) : nil
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(bag.coffee).sans(22).foregroundStyle(Theme.ink).lineLimit(1)
                    Text(bag.facts + (open ? bag.variety.map { " · \($0)" } ?? "" : "")).sans(13).foregroundStyle(Theme.soft).lineLimit(1)
                    if let t = bag.tasting { Text(t).sans(13).foregroundStyle(Theme.soft).lineLimit(2) }
                    if let s { reason(s).sans(13).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                }
                .contentShape(Rectangle())
                .onTapGesture { model.selection = open ? nil : bag.id }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    // The number keeps its place when it turns into a field.
                    Text(model.setting(for: bag).map(formatGrind) ?? "–").sans(44).foregroundStyle(Theme.now)
                        .opacity(open ? 0 : 1)
                        .overlay(alignment: .trailing) {
                            if open { GrindField(bag: bag, size: 44, color: Theme.now, width: 96, trailing: true) }
                        }
                        .onTapGesture { model.selection = bag.id }
                        .accessibilityLabel("Grind \(model.setting(for: bag).map(formatGrind) ?? "unknown")")
                    HStack(spacing: 4) {
                        if open {
                            RatioField(bag: bag, size: 12, width: 44)
                            Text("·").sans(12).foregroundStyle(Theme.soft)
                        } else if let r = bag.ratio {
                            Text(formatRatio(r) + " ·").sans(12).foregroundStyle(Theme.soft)
                        }
                        Text(bag.grind != nil ? "Dialed" : s == nil ? "Not dialed" : "Suggested").sans(12).foregroundStyle(Theme.soft)
                    }
                }
            }
            if open {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 16) {
                        VerdictPicker(bag: bag)
                        Spacer(minLength: 0)
                        Actions(bag: bag)
                    }
                    NotesField(bag: bag)
                }
            }
        }
        .padding(.vertical, 14)
        .modifier(Lifted(open: open))
        .contextMenu { BagMenu(bag: bag) }
        .accessibilityElement(children: .contain)
    }

    /// "A guess" reads as a warning, so it is ink where the rest is grey.
    private func reason(_ s: Suggestion) -> Text {
        let lead = s.confidence == .low
            ? Text("A guess. ").foregroundStyle(Theme.ink)
            : Text(s.confidence == .high ? "Start here. " : "Start near here. ").foregroundStyle(Theme.soft)
        return Text("\(lead)\(Text(s.reason + ".").foregroundStyle(Theme.soft))")
    }
}

// MARK: - Earlier bags

/// One row per bag. Opened, the row itself becomes the editor: the setting becomes a field,
/// and the facts, verdict and notes open underneath.
struct LogBag: View {
    let bag: Bag
    private var model = Model.shared

    init(bag: Bag) { self.bag = bag }

    var body: some View {
        let open = model.selection == bag.id
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                Text(bag.coffee).sans(15).foregroundStyle(Theme.ink).lineLimit(open ? 2 : 1)
                    .frame(width: 290, alignment: .leading)
                    .padding(.top, 8)
                Text(bag.tasting ?? bag.facts).sans(13).foregroundStyle(Theme.soft).lineLimit(open ? 3 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 9)
                VerdictMark(bag: bag)
                    .frame(height: 34)
                Group {
                    if open {
                        RatioField(bag: bag, size: 15, width: 56)
                    } else {
                        Text(bag.ratio.map(formatRatio) ?? "").sans(15).foregroundStyle(Theme.soft)
                    }
                }
                .frame(width: 56, height: 34, alignment: .trailing)
                Group {
                    if open {
                        GrindField(bag: bag, size: 15, color: Theme.ink, width: 40, trailing: true)
                    } else {
                        Text(setting).sans(15).foregroundStyle(bag.grind == nil ? Theme.soft : Theme.ink)
                    }
                }
                .frame(width: 40, height: 34, alignment: .trailing)
            }
            .contentShape(Rectangle())
            .onTapGesture { model.selection = open ? nil : bag.id }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.selection = open ? nil : bag.id }

            if open {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 16) {
                        Text(bag.facts + (bag.variety.map { " · \($0)" } ?? "")).sans(13).foregroundStyle(Theme.soft).lineLimit(1)
                        Spacer(minLength: 16)
                        Actions(bag: bag)
                    }
                    VerdictPicker(bag: bag).padding(.vertical, 4)
                    NotesField(bag: bag)
                }
                .padding(.top, 2)
            }
        }
        .modifier(Lifted(open: open, vertical: 10))
        .padding(.vertical, open ? 6 : 0)
        .contextMenu { BagMenu(bag: bag) }
    }

    private var setting: String {
        if let g = bag.grind { return formatGrind(g) }
        return model.suggestion(for: bag).map { formatGrind($0.grind) } ?? "–"
    }
}

/// What can be done to an opened bag, as quiet words.
struct Actions: View {
    let bag: Bag

    var body: some View {
        HStack(spacing: 16) {
            Action(title: bag.onShelf ? "Take off the shelf" : "Put on the shelf") {
                Model.shared.change(bag.id) { $0.onShelf.toggle() }
            }
            if let link = bag.url.flatMap(URL.init(string:)) {
                Action(title: "Roaster's page") { NSWorkspace.shared.open(link) }
            }
            Action(title: "Delete") { confirmDelete(bag) }
        }
    }
}

// MARK: - Fields

/// A field shows a box only while it has the caret.
struct FieldBox: ViewModifier {
    let active: Bool
    var height: CGFloat = 26

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 6)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 6).fill(active ? Theme.key : .clear))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(active ? Theme.edge : .clear))
            .padding(.horizontal, -6)
    }
}

/// The dialed-in setting, typed where the number stands. Return saves; ↑ and ↓ step one click
/// on the dial; an empty field goes back to the suggestion. A setting the dial lacks is refused.
struct GrindField: View {
    let bag: Bag
    let size: CGFloat
    let color: Color
    let width: CGFloat
    var trailing = false
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Theme.soft))
            .textFieldStyle(.plain)
            .font(Theme.font(size))
            .kerning(Theme.kern(size))
            .foregroundStyle(color)
            .multilineTextAlignment(trailing ? .trailing : .leading)
            .offset(y: Theme.drop(size) / 2)
            .frame(width: width)
            .focused($focused)
            .modifier(FieldBox(active: focused, height: size * 1.25))
            .onSubmit(save)
            .onChange(of: focused) { if !focused { save() } }
            .onKeyPress(.upArrow) { step(1) }
            .onKeyPress(.downArrow) { step(-1) }
            .onAppear { text = bag.grind.map(formatGrind) ?? "" }
            .onChange(of: bag.grind) { text = bag.grind.map(formatGrind) ?? "" }
            .help("Return saves. ↑ and ↓ step one click: 8.4, 9.0. Clear it to go back to the suggestion.")
            .accessibilityLabel("Grind")
    }

    private var placeholder: String { Model.shared.suggestion(for: bag).map { formatGrind($0.grind) } ?? "–" }

    private func step(_ by: Int) -> KeyPress.Result {
        let typed = Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { Dial.step($0, by: by) }
        guard let g = typed ?? Model.shared.setting(for: bag).flatMap({ Dial.step($0, by: by) }) ?? Dial.step(8, by: by) else { return .handled }
        text = formatGrind(g)
        save()
        return .handled
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let g = t.isEmpty ? nil : Double(t).flatMap { Dial.clicks($0) }.map(Dial.setting)
        guard t.isEmpty || g != nil else { text = bag.grind.map(formatGrind) ?? ""; return }
        guard g != bag.grind else { return }
        Model.shared.change(bag.id) { $0.grind = g }
    }
}

/// The shot ratio, typed as 1:2.5 or 2.5. Return saves; an empty field clears it.
struct RatioField: View {
    let bag: Bag
    let size: CGFloat
    let width: CGFloat
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text, prompt: Text("1:–").foregroundStyle(Theme.soft))
            .textFieldStyle(.plain)
            .font(Theme.font(size))
            .foregroundStyle(Theme.soft)
            .multilineTextAlignment(.trailing)
            .offset(y: Theme.drop(size) / 2)
            .frame(width: width)
            .focused($focused)
            .modifier(FieldBox(active: focused, height: max(size * 1.25, 20)))
            .onSubmit(save)
            .onChange(of: focused) { if !focused { save() } }
            .onAppear { text = bag.ratio.map(formatRatio) ?? "" }
            .onChange(of: bag.ratio) { text = bag.ratio.map(formatRatio) ?? "" }
            .help("Ratio, as 1:2.5 or 2.5. Return saves.")
            .accessibilityLabel("Ratio")
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces)
        let r = t.isEmpty ? nil : parseRatio(t)
        guard t.isEmpty || r != nil else { text = bag.ratio.map(formatRatio) ?? ""; return }
        text = r.map(formatRatio) ?? ""
        guard r != bag.ratio else { return }
        Model.shared.change(bag.id) { $0.ratio = r }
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
            .modifier(FieldBox(active: focused, height: 28))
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

// MARK: - Menus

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
    alert.informativeText = "Its grind setting, verdict and notes go with it."
    alert.addButton(withTitle: "Delete")
    alert.addButton(withTitle: "Cancel")
    if alert.runModal() == .alertFirstButtonReturn { Model.shared.delete(bag.id) }
}
