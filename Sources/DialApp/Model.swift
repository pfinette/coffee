import DialCore
import Foundation
import Observation

/// The log as the window sees it. It rereads the file when the `dial` command changes it.
@MainActor @Observable
final class Model {
    static let shared = Model()

    private(set) var bags: [Bag] = []
    var selection: UUID?
    var failure: String?
    var adding = false
    @ObservationIgnored private var seen: Date?
    @ObservationIgnored private var timer: Timer?

    private init() {
        reload()
        selection = bags.first(where: \.onShelf)?.id ?? bags.first?.id
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            MainActor.assumeIsolated { Model.shared.reloadIfChanged() }
        }
    }

    var shelf: [Bag] { bags.filter(\.onShelf) }
    var selected: Bag? { bags.first { $0.id == selection } }

    func suggestion(for bag: Bag) -> Suggestion? { Suggest.grind(for: bag, from: bags) }

    /// The setting shown for a bag: dialed if it has one, else the suggestion.
    func setting(for bag: Bag) -> Double? { bag.grind ?? suggestion(for: bag)?.grind }

    /// Whole numbers around every setting in the log, for the strip and the knob.
    var scale: ClosedRange<Double> {
        let all = bags.compactMap(setting(for:))
        guard let lo = all.min(), let hi = all.max() else { return 4...12 }
        return (lo.rounded(.down) - 1)...(hi.rounded(.up) + 1)
    }

    func sorted(_ by: Int) -> [Bag] {
        let rest = bags.filter { !$0.onShelf }
        switch by {
        case 1: return rest.sorted { ($0.rating ?? 0, $1.coffee) > ($1.rating ?? 0, $0.coffee) }
        case 2: return rest.sorted { $0.added > $1.added }
        default: return rest.sorted { (setting(for: $0) ?? 0) < (setting(for: $1) ?? 0) }
        }
    }

    // MARK: - Changes

    func change(_ id: UUID, _ edit: @escaping (inout Bag) -> Void) {
        perform { bags in
            if let i = bags.firstIndex(where: { $0.id == id }) { edit(&bags[i]) }
        }
    }

    func add(_ bag: Bag) {
        var bag = bag
        bag.suggested = suggestion(for: bag)?.grind
        bag.onShelf = true
        perform { $0.append(bag) }
        selection = bag.id
    }

    func delete(_ id: UUID) {
        perform { $0.removeAll { $0.id == id } }
        if selection == id { selection = shelf.first?.id ?? bags.first?.id }
    }

    private func perform(_ edit: (inout [Bag]) -> Void) {
        do {
            try Store.update(edit)
            reload()
        } catch {
            failure = "COULDN'T SAVE"
        }
    }

    func reload() {
        do {
            bags = try Store.load()
            seen = Store.modified()
            failure = nil
        } catch {
            failure = "COULDN'T READ LOG"
        }
    }

    private func reloadIfChanged() {
        if Store.modified() != seen { reload() }
    }
}
