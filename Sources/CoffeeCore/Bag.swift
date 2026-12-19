import Foundation

/// One bag of coffee and how it pulls on Pascal's grinder.
public struct Bag: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var roaster: String
    public var coffee: String
    public var origin: String
    public var process: Processing
    public var roast: Roast
    public var decaf: Bool
    public var variety: String?

    /// The roaster's tasting notes, such as "cherry cola, blood orange".
    public var tasting: String?

    /// The dialed-in setting. Nil until the bag has been dialed.
    public var grind: Double?

    /// What was suggested when the bag came in. Kept to learn from the miss.
    public var suggested: Double?

    /// Grams out per gram in: 2.5 is a 1:2.5 shot. Nil until known.
    public var ratio: Double?

    /// Whether Pascal would buy it again. Nil until rated.
    public var verdict: Verdict?

    /// Why a bag was a pass. Nil unless it was.
    public var reasons: [Reason]?
    public var notes: String
    public var onShelf: Bool
    public var added: Date
    public var url: String?

    public init(id: UUID = UUID(), roaster: String, coffee: String, origin: String, process: Processing, roast: Roast = .light,
                decaf: Bool = false, variety: String? = nil, tasting: String? = nil, grind: Double? = nil, suggested: Double? = nil, ratio: Double? = nil,
                verdict: Verdict? = nil, reasons: [Reason]? = nil, notes: String = "", onShelf: Bool = false, added: Date = Date(), url: String? = nil) {
        self.id = id
        self.roaster = roaster
        self.coffee = coffee
        self.origin = origin
        self.process = process
        self.roast = roast
        self.decaf = decaf
        self.variety = variety
        self.tasting = tasting
        self.grind = grind
        self.suggested = suggested
        self.ratio = ratio
        self.verdict = verdict
        self.reasons = reasons
        self.notes = notes
        self.onShelf = onShelf
        self.added = added
        self.url = url
    }

    /// Sets the verdict. Reasons stay only on a pass.
    public mutating func rate(_ v: Verdict?) {
        verdict = v
        if v != .pass { reasons = nil }
    }

    /// Adds or removes a reason, keeping them in their listed order.
    public mutating func toggle(_ r: Reason) {
        let now = Set(reasons ?? []).symmetricDifference([r])
        let kept = Reason.allCases.filter(now.contains)
        reasons = kept.isEmpty ? nil : kept
    }

    /// "Pass · flat, muddy", "Again", or nil.
    public var verdictText: String? {
        verdict.map { v in v.label + (reasons.map { " · " + $0.map(\.rawValue).joined(separator: ", ") } ?? "") }
    }

    /// The name without a leading "Decaf" or origin: "Young Producers" for "Colombia Young Producers".
    public var shortName: String {
        var words = coffee.split(separator: " ").map(String.init)
        for drop in ["decaf", origin.lowercased()] where words.count > 1 && words[0].lowercased() == drop { words.removeFirst() }
        return words.joined(separator: " ")
    }

    /// "Perc · co-ferment · Colombia", with "decaf" when it is one.
    public var facts: String {
        ([roaster, process.label] + (decaf ? ["decaf"] : []) + [origin]).filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Pass, buy it again, or a standout. Ordered worst to best.
public enum Verdict: String, Codable, CaseIterable, Sendable, Comparable {
    case pass, again, standout

    public var label: String { rawValue.capitalized }
    public var rank: Int { Verdict.allCases.firstIndex(of: self)! }
    public static func < (a: Verdict, b: Verdict) -> Bool { a.rank < b.rank }
}

/// Why a bag was a pass. Flat and wild are too little and too much character.
/// Sour and muddy are too sharp and too heavy.
public enum Reason: String, Codable, CaseIterable, Sendable {
    case flat, wild, sour, muddy

    public var label: String { rawValue.capitalized }
}

public enum Processing: String, Codable, CaseIterable, Sendable {
    case washed, honey, natural, anaerobic, coferment, unknown

    public var label: String {
        switch self {
        case .coferment: "co-ferment"
        case .unknown: ""
        default: rawValue
        }
    }
}

public enum Roast: String, Codable, CaseIterable, Sendable {
    case light, medium, dark

    var step: Double {
        switch self {
        case .light: 0
        case .medium: 1
        case .dark: 2
        }
    }
}

/// Grind settings print with one decimal: 8.4, 5.0.
public func formatGrind(_ g: Double) -> String { String(format: "%.1f", g) }

/// The grinder's dial has five clicks per number: 8.0, 8.1, 8.2, 8.3, 8.4, then 9.0.
/// Math on settings runs in clicks, so 8.4 and 9.0 sit one click apart.
public enum Dial {
    public static let clicksPerNumber = 5

    /// 8.4 → 44 clicks. Nil for a setting the dial doesn't have, such as 8.7.
    public static func clicks(_ g: Double) -> Int? {
        let tenths = Int((g * 10).rounded())
        guard tenths >= 0, tenths % 10 < clicksPerNumber else { return nil }
        return tenths / 10 * clicksPerNumber + tenths % 10
    }

    /// 44 clicks → 8.4.
    public static func setting(_ clicks: Int) -> Double {
        let c = max(clicks, 0)
        return Double(c / clicksPerNumber) + Double(c % clicksPerNumber) / 10
    }

    /// The nearest real setting to a click count that came out of averaging.
    public static func setting(nearest clicks: Double) -> Double { setting(Int(clicks.rounded())) }

    /// Moves a setting by whole clicks: 8.4 up one is 9.0.
    public static func step(_ g: Double, by n: Int) -> Double? { clicks(g).map { setting($0 + n) } }

    public static let hint = "The dial goes 8.0, 8.1, 8.2, 8.3, 8.4, then 9.0."
}

/// Ratios print as 1:2, 1:2.5, 1:2.25.
public func formatRatio(_ r: Double) -> String {
    var s = String(format: "%.2f", r)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return "1:" + s
}

/// Reads "1:2.5", "2.5" or "1:2,5" as 2.5, rounded to a hundredth.
public func parseRatio(_ s: String) -> Double? {
    var t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
    if t.hasPrefix("1:") { t.removeFirst(2) }
    guard let r = Double(t), r > 0 else { return nil }
    return (r * 100).rounded() / 100
}

// MARK: - Store

/// The log is one JSON file, shared by the app and the `coffee` command.
/// Every change reads the file fresh, applies itself, and writes atomically,
/// so neither side overwrites the other's edits.
public enum Store {
    public static var url: URL {
        if let path = ProcessInfo.processInfo.environment["COFFEE_DATA"] { return URL(fileURLWithPath: path) }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/coffee/coffees.json")
    }

    public static func load() throws -> [Bag] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try decoder.decode([Bag].self, from: Data(contentsOf: url))
    }

    @discardableResult
    public static func update<T>(_ change: (inout [Bag]) throws -> T) throws -> T {
        var bags = try load()
        let result = try change(&bags)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(bags).write(to: url, options: .atomic)
        return result
    }

    public static func modified() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

// MARK: - Finding a bag by name

public struct CoffeeError: Error, LocalizedError {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

extension Array where Element == Bag {
    /// The bag with its roaster spelled as the log already spells it: "Perc Coffee" becomes "Perc".
    public func matchingRoaster(_ bag: Bag) -> Bag {
        let r = bag.roaster.lowercased()
        guard !r.isEmpty, let known = map(\.roaster).first(where: { k in
            let k = k.lowercased()
            return !k.isEmpty && (r.hasPrefix(k) || k.hasPrefix(r))
        }) else { return bag }
        var b = bag
        b.roaster = known
        return b
    }

    /// The one bag whose id starts with `query` or whose name contains it.
    public func index(matching query: String) throws -> Int {
        let q = query.lowercased()
        if let i = firstIndex(where: { $0.id.uuidString.lowercased().hasPrefix(q) }), q.count >= 4 { return i }
        let hits = indices.filter { "\(self[$0].roaster) \(self[$0].coffee)".lowercased().contains(q) }
        if hits.count == 1 { return hits[0] }
        if let exact = hits.first(where: { self[$0].coffee.lowercased() == q }) { return exact }
        if hits.isEmpty { throw CoffeeError("No bag matches \"\(query)\".") }
        throw CoffeeError("\"\(query)\" matches \(hits.count) bags: " + hits.map { self[$0].coffee }.joined(separator: ", "))
    }
}
