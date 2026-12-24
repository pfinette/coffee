import CoffeeCore
import Foundation

let usage = """
coffee: a log built around grinder settings.

  coffee [list] [--json]           every bag, shelf first; --json adds suggestions
  coffee new <link|text> [--dry]   DeepSeek reads the bag, a starting grind is suggested, the bag goes on the shelf
  coffee add --coffee C --origin O --process P [--roaster R] [--roast light|medium|dark] [--decaf]
           [--variety V] [--tasting T] [--grind G] [--ratio R] [--verdict V] [--notes T] [--shelf] [--dry]
  coffee grind <bag> <setting>     record the dialed-in setting
  coffee ratio <bag> <ratio>       record the shot ratio, as 1:2.5 or 2.5; "-" clears it
  coffee rate <bag> <verdict> [reasons] [notes]
                                   rate it: pass, again or standout. A pass can add
                                   flat, wild, sour or muddy before the comment.
  coffee note <bag> <text>         replace the comment
  coffee set <bag> [--coffee C] [--roaster R] [--origin O] [--process P] [--roast R] [--variety V]
           [--tasting T] [--url U] [--ratio R] [--decaf yes|no]   correct a bag's facts
  coffee shelf <bag> [--off]       put a bag on the shelf or take it off
  coffee rm <bag>                  delete a bag
  coffee path                      print the data file's path

<bag> is any unique part of the name, or the start of its id.
Processes: washed, honey, natural, anaerobic, coferment, unknown.
Data: ~/.config/coffee/coffees.json, or $COFFEE_DATA.
"""

struct Args {
    var positional: [String] = []
    var options: [String: String] = [:]
    var flags: Set<String> = []

    init(_ raw: [String], flags known: Set<String>) {
        var i = 0
        while i < raw.count {
            let a = raw[i]
            if a.hasPrefix("--") {
                let name = String(a.dropFirst(2))
                if known.contains(name) { flags.insert(name) } else if i + 1 < raw.count { options[name] = raw[i + 1]; i += 1 }
            } else { positional.append(a) }
            i += 1
        }
    }

    func required(_ key: String) throws -> String {
        guard let v = options[key], !v.isEmpty else { throw CoffeeError("Missing --\(key).") }
        return v
    }
}

func number(_ s: String) throws -> Double {
    guard let g = Double(s.replacingOccurrences(of: ",", with: ".")) else { throw CoffeeError("\"\(s)\" isn't a grind setting.") }
    guard Dial.clicks(g) != nil else { throw CoffeeError("\(s) isn't on the dial. \(Dial.hint)") }
    return (g * 10).rounded() / 10
}

func ratio(_ s: String) throws -> Double {
    guard let r = parseRatio(s) else { throw CoffeeError("\"\(s)\" isn't a ratio. Write it as 1:2.5 or 2.5.") }
    return r
}

func verdict(_ s: String) throws -> Verdict {
    guard let v = Verdict(rawValue: s.lowercased()) else { throw CoffeeError("A verdict is pass, again or standout.") }
    return v
}

func line(_ b: Bag, _ log: [Bag]) -> String {
    let g: String
    if let grind = b.grind { g = formatGrind(grind) + " " } else if let s = Suggest.grind(for: b, from: log) {
        g = formatGrind(s.grind) + "?"
    } else { g = "  - " }
    let r = (b.ratio.map(formatRatio) ?? "").padding(toLength: 6, withPad: " ", startingAt: 0)
    let name = b.coffee.padding(toLength: 40, withPad: " ", startingAt: 0)
    return "\((b.verdict?.rawValue ?? "").padding(toLength: 8, withPad: " ", startingAt: 0))  \(g.leftPadded(5))  \(r)  \(name)  \(b.facts)"
}

extension String {
    func leftPadded(_ n: Int) -> String { count >= n ? self : String(repeating: " ", count: n - count) + self }
}

/// A bag as JSON, with the current suggestion for bags not yet dialed.
func json(_ bags: [Bag], _ log: [Bag]) throws -> String {
    let e = JSONEncoder()
    e.dateEncodingStrategy = .iso8601
    let objects: [[String: Any]] = try bags.map { b in
        var o = try JSONSerialization.jsonObject(with: e.encode(b)) as! [String: Any]

        // Decimal keeps 8.3 from printing as 8.3000000000000007.
        func tidy(_ g: Double) -> Decimal { Decimal(string: formatGrind(g))! }
        if let g = b.grind { o["grind"] = tidy(g) }
        if let g = b.suggested { o["suggested"] = tidy(g) }
        if let r = b.ratio { o["ratio"] = Decimal(string: String(format: "%.2f", r))! }
        if b.grind == nil, let s = Suggest.grind(for: b, from: log) {
            o["suggestion"] = ["grind": tidy(s.grind), "confidence": s.confidence.rawValue, "reason": s.reason]
        }
        return o
    }
    let data = try JSONSerialization.data(withJSONObject: objects, options: [.prettyPrinted, .sortedKeys])
    return String(decoding: data, as: UTF8.self)
}

/// Saves a new bag with its suggestion recorded, then prints it.
func store(_ bag: Bag, dry: Bool, asJSON: Bool) throws {
    var bag = bag
    let log = try Store.load()
    bag = log.matchingRoaster(bag)
    let s = Suggest.grind(for: bag, from: log)
    if bag.grind == nil { bag.suggested = s?.grind }
    if !dry { try Store.update { $0.append(bag) } }
    if asJSON { print(try json([bag], log)); return }
    print(bag.coffee)
    print("  " + bag.facts + (bag.tasting.map { " · \($0)" } ?? ""))
    if let r = bag.ratio { print("  Ratio \(formatRatio(r))") }
    if let g = bag.grind {
        print("  Grind \(formatGrind(g))")
    } else if let s {
        print("  Start at \(formatGrind(s.grind)), \(s.confidence.rawValue) confidence. \(s.reason).")
    } else {
        print("  No dialed bags yet to suggest from.")
    }
    if dry { print("  Not saved (--dry).") }
}

func main() async throws {
    var raw = Array(CommandLine.arguments.dropFirst())
    let command = raw.first.map { $0.hasPrefix("--") ? "list" : $0 } ?? "list"
    if !raw.isEmpty, !raw[0].hasPrefix("--") { raw.removeFirst() }
    let args = Args(raw, flags: ["json", "dry", "decaf", "shelf", "off"])
    let p = args.positional

    switch command {
    case "list", "ls":
        let log = try Store.load()
        if args.flags.contains("json") { print(try json(log, log)); return }
        if log.isEmpty { print("No bags yet. Add one with: coffee new <link>"); return }
        let shelf = log.filter(\.onShelf)
        if !shelf.isEmpty {
            print("ON THE SHELF")
            shelf.forEach { print(line($0, log)) }
            print("")
        }
        log.filter { !$0.onShelf }.sorted { ($0.grind ?? 0) < ($1.grind ?? 0) }.forEach { print(line($0, log)) }

    case "new":
        guard !p.isEmpty else { throw CoffeeError("Give a link or the bag's description.") }
        var bag = try await Reader.read(p.joined(separator: " "))
        bag.onShelf = true
        try store(bag, dry: args.flags.contains("dry"), asJSON: args.flags.contains("json"))

    case "add":
        let o = args.options
        guard let process = Processing(rawValue: o["process"] ?? "unknown") else { throw CoffeeError("Unknown process \"\(o["process"]!)\".") }
        guard let roast = Roast(rawValue: o["roast"] ?? "light") else { throw CoffeeError("Roast is light, medium or dark.") }
        let bag = Bag(roaster: o["roaster"] ?? "", coffee: try args.required("coffee"), origin: try args.required("origin"),
                      process: process, roast: roast, decaf: args.flags.contains("decaf"), variety: o["variety"],
                      tasting: o["tasting"], grind: try o["grind"].map(number), ratio: try o["ratio"].map(ratio), verdict: try o["verdict"].map(verdict),
                      notes: o["notes"] ?? "", onShelf: args.flags.contains("shelf"))
        try store(bag, dry: args.flags.contains("dry"), asJSON: args.flags.contains("json"))

    case "grind":
        guard p.count == 2 else { throw CoffeeError("Usage: coffee grind <bag> <setting>") }
        let g = try number(p[1])
        let name = try Store.update { bags in let i = try bags.index(matching: p[0]); bags[i].grind = g; return bags[i].coffee }
        print("\(name): \(formatGrind(g))")

    case "ratio":
        guard p.count == 2 else { throw CoffeeError("Usage: coffee ratio <bag> <ratio>") }
        let r = p[1] == "-" ? nil : try ratio(p[1])
        let name = try Store.update { bags in let i = try bags.index(matching: p[0]); bags[i].ratio = r; return bags[i].coffee }
        print("\(name): \(r.map(formatRatio) ?? "no ratio")")

    case "rate":
        guard p.count >= 2 else { throw CoffeeError("Usage: coffee rate <bag> <verdict> [reasons] [notes]") }
        let v = try verdict(p[1])

        // Reason words come first. The rest is the comment.
        let rest = p.dropFirst(2)
        let reasons = rest.prefix { Reason(rawValue: $0.lowercased()) != nil }.compactMap { Reason(rawValue: $0.lowercased()) }
        if !reasons.isEmpty, v != .pass { throw CoffeeError("Only a pass takes reasons.") }
        let notes = rest.dropFirst(reasons.count).joined(separator: " ")
        let (name, text) = try Store.update { bags in
            let i = try bags.index(matching: p[0])
            bags[i].rate(v)
            bags[i].reasons = nil
            Set(reasons).forEach { bags[i].toggle($0) }
            if !notes.isEmpty { bags[i].notes = notes }
            return (bags[i].coffee, bags[i].verdictText ?? "")
        }
        print("\(name): \(text)")

    case "note":
        guard p.count >= 2 else { throw CoffeeError("Usage: coffee note <bag> <text>") }
        let name = try Store.update { bags in
            let i = try bags.index(matching: p[0]); bags[i].notes = p.dropFirst().joined(separator: " "); return bags[i].coffee
        }
        print("\(name): noted")

    case "set":
        guard p.count == 1, !args.options.isEmpty else { throw CoffeeError("Usage: coffee set <bag> --field value") }
        let o = args.options
        let known: Set<String> = ["coffee", "roaster", "origin", "process", "roast", "variety", "tasting", "url", "ratio", "decaf"]
        if let bad = o.keys.first(where: { !known.contains($0) }) { throw CoffeeError("Unknown field --\(bad).") }
        let process = try o["process"].map { v in try Processing(rawValue: v) ?? { throw CoffeeError("Unknown process \"\(v)\".") }() }
        let roast = try o["roast"].map { v in try Roast(rawValue: v) ?? { throw CoffeeError("Roast is light, medium or dark.") }() }
        let r = try o["ratio"].map { $0.isEmpty || $0 == "-" ? nil : try ratio($0) }
        let name = try Store.update { bags in
            let i = try bags.index(matching: p[0])
            if let r { bags[i].ratio = r }
            if let v = o["coffee"] { bags[i].coffee = v }
            if let v = o["roaster"] { bags[i].roaster = v }
            if let v = o["origin"] { bags[i].origin = v }
            if let v = process { bags[i].process = v }
            if let v = roast { bags[i].roast = v }
            if let v = o["variety"] { bags[i].variety = v.isEmpty ? nil : v }
            if let v = o["tasting"] { bags[i].tasting = v.isEmpty ? nil : v }
            if let v = o["url"] { bags[i].url = v.isEmpty ? nil : v }
            if let v = o["decaf"] { bags[i].decaf = ["yes", "true", "1"].contains(v.lowercased()) }
            return bags[i].coffee
        }
        print("\(name): updated")

    case "shelf":
        guard p.count == 1 else { throw CoffeeError("Usage: coffee shelf <bag> [--off]") }
        let on = !args.flags.contains("off")
        let name = try Store.update { bags in let i = try bags.index(matching: p[0]); bags[i].onShelf = on; return bags[i].coffee }
        print("\(name): \(on ? "on the shelf" : "off the shelf")")

    case "rm":
        guard p.count == 1 else { throw CoffeeError("Usage: coffee rm <bag>") }
        let name = try Store.update { bags in let i = try bags.index(matching: p[0]); return bags.remove(at: i).coffee }
        print("Deleted \(name)")

    case "path":
        print(Store.url.path)

    case "help", "-h", "--help":
        print(usage)

    default:
        throw CoffeeError("Unknown command \"\(command)\".\n\n\(usage)")
    }
}

do { try await main() } catch {
    FileHandle.standardError.write(Data("coffee: \(error.localizedDescription)\n".utf8))
    exit(1)
}
