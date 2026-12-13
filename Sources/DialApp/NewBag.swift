import DialCore
import SwiftUI

/// Paste a link or a description, let Claude read it, see where the bag lands, add it.
struct NewBagPanel: View {
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var bag: Bag?
    @State private var reading = false
    @State private var failure: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("NEW BAG").font(.din(15)).tracking(3).foregroundStyle(Theme.ink)
                Spacer()
                LCD(text: lcd, color: failure == nil ? Theme.screenText : Theme.error)
                    .help(failure ?? "")
            }
            if let bag { result(bag) } else { paste }
            HStack(spacing: 12) {
                Text(bag == nil ? "CLAUDE READS THE PAGE" : "ADDS IT TO THE SHELF").printed()
                Spacer()
                HardwareKey(legend: "CANCEL") { dismiss() }.keyboardShortcut(.cancelAction)
                if bag == nil {
                    HardwareKey(legend: "READ", lit: true, enabled: !reading && !input.isBlank, action: read)
                        .keyboardShortcut(.defaultAction)
                } else {
                    HardwareKey(legend: "ADD", lit: true) {
                        Model.shared.add(bag!)
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(16)
        .frame(width: 560)
        .background(Theme.face)
        .onAppear { focused = true }
    }

    private var lcd: String {
        if reading { return "READING…" }
        if failure != nil { return "COULDN'T READ" }
        return bag == nil ? "READY" : "READ"
    }

    private var paste: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $input)
                .font(.mono(12)).foregroundStyle(Theme.screenText)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(8)
            if input.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PASTE A LINK OR THE BAG'S DESCRIPTION").font(.mono(12)).tracking(1).foregroundStyle(Theme.screenText)
                    Text("Claude pulls out the process, origin and roast.\nDial starts you from the bags most like it.")
                        .font(.mono(11)).foregroundStyle(Theme.screenDim)
                }
                .padding(13)
                .allowsHitTesting(false)
            }
            if let failure {
                Text(failure).font(.mono(11)).foregroundStyle(Theme.error).lineLimit(3)
                    .padding(13)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, .dark)
        .frame(height: 140)
        .screen()
    }

    private func result(_ bag: Bag) -> some View {
        let s = Model.shared.suggestion(for: bag)
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(bag.coffee).font(.mono(15)).foregroundStyle(Theme.screenText).lineLimit(2)
                Text(bag.facts + (bag.variety.map { " · \($0)" } ?? "")).font(.mono(11)).foregroundStyle(Theme.screenDim)
                if let t = bag.tasting { Text(t).font(.mono(11)).foregroundStyle(Theme.screenDim).lineLimit(2) }
                if let s { Text(s.reason + ".").font(.mono(11)).foregroundStyle(Theme.screenDim).lineLimit(3).padding(.top, 4) }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(s.map { formatGrind($0.grind) } ?? "–").font(.mono(40)).foregroundStyle(Theme.accent)
                Text(s.map { $0.confidence == .low ? "A GUESS" : "START HERE" } ?? "NO MATCHES")
                    .font(.mono(10)).tracking(1.5).foregroundStyle(s?.confidence == .low ? Theme.screenText : Theme.screenDim)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        .screen()
    }

    private func read() {
        reading = true
        failure = nil
        let text = input
        Task {
            do { bag = try await Reader.read(text) } catch { failure = error.localizedDescription }
            reading = false
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
