import CoffeeCore
import SwiftUI

/// Paste a link or a description, let DeepSeek read it, see the starting setting, add it to the shelf.
struct NewBagPanel: View {
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var bag: Bag?
    @State private var reading = false
    @State private var failure: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New bag").sans(26).foregroundStyle(Theme.ink)
            if let bag { result(bag) } else { paste }
            if let failure {
                Text(failure).sans(13).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Spacer()
                Key(title: "Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                if let bag {
                    Key(title: "Add to the shelf") {
                        Model.shared.add(bag)
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                } else {
                    Key(title: reading ? "Reading…" : "Read", enabled: !reading && !input.isBlank, action: read)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(28)
        .frame(width: 580)
        .background(Theme.body)
        .onAppear { focused = true }
    }

    private var paste: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $input)
                    .font(Theme.font(15))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(4)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .padding(8)
                if input.isEmpty {
                    Text("Paste a link to the bag, or its description").sans(15).foregroundStyle(Theme.soft)
                        .padding(.horizontal, 13).padding(.top, 8)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 130)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.key))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.edge))
            Text("DeepSeek reads the process, origin and roast. The starting grind comes from the bags most like it.")
                .sans(13).foregroundStyle(Theme.soft)
        }
    }

    private func result(_ bag: Bag) -> some View {
        let s = Model.shared.suggestion(for: bag)
        return HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text(bag.coffee).sans(22).foregroundStyle(Theme.ink).lineLimit(2)
                Text(bag.facts + (bag.variety.map { " · \($0)" } ?? "")).sans(13).foregroundStyle(Theme.soft)
                if let t = bag.tasting { Text(t).sans(13).foregroundStyle(Theme.soft).lineLimit(2) }
                if let s {
                    Text("\(s.confidence == .low ? "A guess. " : "")\(s.reason).").sans(13)
                        .foregroundStyle(Theme.soft).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(s.map { formatGrind($0.grind) } ?? "–").sans(44).foregroundStyle(Theme.now)
                Text((bag.ratio.map { formatRatio($0) + " · " } ?? "") + (s == nil ? "No bags to compare" : "Suggested"))
                    .sans(12).foregroundStyle(Theme.soft)
            }
        }
        .frame(minHeight: 130, alignment: .top)
    }

    private func read() {
        reading = true
        failure = nil
        let text = input
        Task {
            do { bag = Model.shared.bags.matchingRoaster(try await Reader.read(text)) } catch { failure = error.localizedDescription }
            reading = false
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
