import Foundation

/// A starting grind for a new bag, drawn from the dialed bags most like it.
public struct Suggestion: Equatable, Sendable {
    public enum Confidence: String, Sendable { case high, medium, low }

    public let grind: Double
    public let confidence: Confidence
    public let neighbors: [Bag]

    /// "Like Young Producers (9.1), Franky Hoyos Adv Natural (8.3)"
    public var reason: String {
        "Like " + neighbors.map { "\($0.shortName) (\(formatGrind($0.grind ?? 0)))" }.joined(separator: ", ")
    }
}

public enum Suggest {
    /// Nearest neighbors by process, origin, roast, decaf and roaster.
    /// Closer bags and better-rated bags count more, since a pass often
    /// means the bag was never dialed right. Past misses shift the result.
    public static func grind(for bag: Bag, from log: [Bag]) -> Suggestion? {
        let dialed = log.filter { $0.grind != nil && $0.id != bag.id }
        guard !dialed.isEmpty else { return nil }

        let near = dialed.map { (bag: $0, d: distance(bag, $0)) }.sorted { $0.d < $1.d }.prefix(3)
        let clicks: [Double] = near.map { Double(Dial.clicks($0.bag.grind!) ?? 0) }
        let weights: [Double] = near.map { 1 / ($0.d + 0.5) * trust($0.bag.verdict) }
        let total = weights.reduce(0, +)
        let mean = zip(clicks, weights).map { $0 * $1 }.reduce(0, +) / total
        let spread = (zip(clicks, weights).map { pow($0 - mean, 2) * $1 }.reduce(0, +) / total).squareRoot()

        let g = Dial.setting(nearest: mean + bias(log))
        let closest: Double = near.first!.d
        let confidence: Suggestion.Confidence =
            closest > 1.5 || spread > 5 ? .low : closest <= 0.5 && spread <= 2.5 ? .high : .medium
        return Suggestion(grind: g, confidence: confidence, neighbors: near.map(\.bag))
    }

    static func distance(_ a: Bag, _ b: Bag) -> Double {
        var d = processGap(a.process, b.process)
        d += a.origin.lowercased() == b.origin.lowercased() ? 0 : region(a.origin) == region(b.origin) && region(a.origin) != nil ? 0.5 : 1.5
        d += a.decaf == b.decaf ? 0 : 1.5
        d += abs(a.roast.step - b.roast.step) * 1.5
        d += a.roaster.lowercased() == b.roaster.lowercased() ? 0 : 0.5
        return d
    }

    /// Processes sit on a line from clean to wild: washed, honey, natural, anaerobic, co-ferment.
    static func processGap(_ a: Processing, _ b: Processing) -> Double {
        let order: [Processing] = [.washed, .honey, .natural, .anaerobic, .coferment]
        guard let i = order.firstIndex(of: a), let j = order.firstIndex(of: b) else { return 1 }
        return min(Double(abs(i - j)) * 0.7, 2)
    }

    static func trust(_ v: Verdict?) -> Double {
        switch v {
        case .pass: 0.7
        case .again: 0.9
        case .standout: 1.0
        case nil: 0.8
        }
    }

    /// Half the average gap, in clicks, between what was suggested and where bags ended up.
    static func bias(_ log: [Bag]) -> Double {
        let misses = log.compactMap { b -> Double? in
            guard let g = b.grind.flatMap(Dial.clicks), let s = b.suggested.flatMap(Dial.clicks) else { return nil }
            return Double(g - s)
        }
        return misses.isEmpty ? 0 : misses.reduce(0, +) / Double(misses.count) / 2
    }

    static func region(_ origin: String) -> String? {
        let o = origin.lowercased()
        let regions: [String: [String]] = [
            "east africa": ["ethiopia", "kenya", "rwanda", "burundi", "uganda", "tanzania", "congo", "drc"],
            "latin america": ["colombia", "peru", "brazil", "bolivia", "ecuador", "guatemala", "honduras", "nicaragua",
                              "el salvador", "costa rica", "panama", "mexico"],
            "asia": ["sumatra", "indonesia", "java", "sulawesi", "yemen", "india", "china", "myanmar", "thailand",
                     "vietnam", "papua new guinea", "timor"],
        ]
        return regions.first { $0.value.contains { o.contains($0) } }?.key
    }
}
