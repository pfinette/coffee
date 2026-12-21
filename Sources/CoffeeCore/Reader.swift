import Foundation

/// Turns a product link or a pasted description into a Bag, with Claude reading the copy.
public enum Reader {
    public static func read(_ input: String) async throws -> Bag {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw CoffeeError("Paste a link or the bag's description.") }
        let link = URL(string: trimmed).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil }
        var page = trimmed
        if let link { page = try await fetch(link) }
        var bag = try await extract(page)
        if let link, var c = URLComponents(url: link, resolvingAgainstBaseURL: false) {
            c.query = nil
            bag.url = c.url?.absoluteString
        }
        return bag
    }

    // MARK: - Fetching

    /// Shopify shops, Perc among them, serve a product's data at the same path plus `.json`.
    static func fetch(_ url: URL) async throws -> String {
        if url.path.contains("/products/"), var c = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            c.query = nil
            c.path += ".json"
            if let json = c.url, let data = try? await get(json),
               let product = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["product"] as? [String: Any] {
                var parts = ["vendor", "title", "product_type", "tags", "body_html"].compactMap { k in product[k].map { "\(k): \($0)" } }

                // Perc prints its espresso recipe on the page, not in the product data.
                if let page = try? await get(url), let recipe = espresso(in: String(decoding: page, as: UTF8.self)) {
                    parts.append(recipe)
                }
                return strip(parts.joined(separator: "\n"))
            }
        }
        return strip(String(decoding: try await get(url), as: UTF8.self))
    }

    static func get(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.setValue("Mozilla/5.0 (Macintosh) Coffee/0.1", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw CoffeeError("Couldn't open \(url.host() ?? "the link").") }
        return data
    }

    /// "Espresso recipe: dose 16g, yield 40g" from a page's brew block, such as Perc's
    /// "Breville Espresso | GRIND: 8 | DOSE: 16g | WATER: 40g".
    static func espresso(in html: String) -> String? {
        let pattern = #"(?is)espresso.{0,80}?dose:\s*(\d+(?:\.\d+)?)\s*g.{0,40}?(?:water|yield|out):\s*(\d+(?:\.\d+)?)\s*g"#
        guard let m = strip(html).firstMatch(of: try! Regex(pattern)),
              let dose = m[1].substring, let out = m[2].substring else { return nil }
        return "Espresso recipe: dose \(dose)g, yield \(out)g"
    }

    /// Visible text only, capped so a bloated page stays a small request.
    static func strip(_ html: String) -> String {
        var s = html
        for pattern in ["(?is)<(script|style|svg|noscript)[^>]*>.*?</\\1>", "(?s)<[^>]+>", "&nbsp;"] {
            s = s.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        s = s.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return String(s.prefix(40_000))
    }

    // MARK: - Claude

    struct Facts: Decodable {
        let roaster, coffee, origin, process, roast, variety, tasting: String
        let decaf: Bool
        let espresso_dose, espresso_yield: Double
    }

    static let system = """
    You read coffee product pages and bag descriptions and pull out the facts a home espresso maker needs \
    to pick a grind setting. Use only what the text says.

    - coffee: the name as the roaster labels it, without the roaster's name, e.g. "Colombia Andres Martinez Chamomile".
    - roaster: the company that roasted it. Empty if the text doesn't say.
    - origin: the country, e.g. "Colombia". Use "Sumatra" or "Java" as written for Indonesian coffees. "Blend" for blends.
    - process: washed (also fully washed), honey (also semi-washed, pulped natural, wet-hulled), natural (also dry, \
    "advanced natural"), anaerobic (also carbonic maceration, extended or cold fermentation), coferment (any coffee \
    fermented with added fruit, spices, flowers, yeasts or flavorings, including "co-ferment" and "infused"). \
    unknown if the text doesn't say.
    - roast: light unless the text says medium or dark, or calls it an espresso roast with chocolate-heavy notes (medium).
    - decaf: true only for decaffeinated coffee.
    - variety: e.g. "Pink Bourbon". Empty if not given.
    - tasting: the roaster's tasting notes, lowercase, comma-separated, e.g. "cherry cola, simple syrup, blood orange".
    - espresso_dose, espresso_yield: grams in and grams out of the roaster's espresso recipe, e.g. 16 and 40. \
    The yield may be called water, yield or out. A ratio such as 1:2.5 alone means dose 1 and yield 2.5. \
    0 for both if the text gives no espresso recipe.
    """

    static let schema: [String: Any] = [
        "type": "object",
        "additionalProperties": false,
        "required": ["roaster", "coffee", "origin", "process", "roast", "decaf", "variety", "tasting", "espresso_dose", "espresso_yield"],
        "properties": [
            "roaster": ["type": "string"],
            "coffee": ["type": "string"],
            "origin": ["type": "string"],
            "process": ["type": "string", "enum": Processing.allCases.map(\.rawValue)],
            "roast": ["type": "string", "enum": Roast.allCases.map(\.rawValue)],
            "decaf": ["type": "boolean"],
            "variety": ["type": "string"],
            "tasting": ["type": "string"],
            "espresso_dose": ["type": "number"],
            "espresso_yield": ["type": "number"],
        ],
    ]

    static func extract(_ text: String) async throws -> Bag {
        let body: [String: Any] = [
            "model": "claude-opus-5-6",
            "max_tokens": 16000,
            // On a safety decline, the API retries on a fallback model inside the same call.
            "fallbacks": "default",
            "system": system,
            "output_config": ["effort": "low", "format": ["type": "json_schema", "schema": schema]],
            "messages": [["role": "user", "content": text]],
        ]
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        switch try Credentials.find() {
        case let .key(k): req.setValue(k, forHTTPHeaderField: "x-api-key")
        case let .token(t): req.setValue("Bearer \(t)", forHTTPHeaderField: "authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let message = (json["error"] as? [String: Any])?["message"] as? String ?? "HTTP \(status)"
            throw CoffeeError("Claude answered \(status): \(message)")
        }
        guard json["stop_reason"] as? String != "refusal" else { throw CoffeeError("Claude declined to read this page.") }
        guard json["stop_reason"] as? String != "schema_enforcement_failed" else { throw CoffeeError("Claude's answer didn't match the bag format. Try again.") }
        let blocks = json["content"] as? [[String: Any]] ?? []
        guard let out = blocks.first(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let facts = try? JSONDecoder().decode(Facts.self, from: Data(out.utf8))
        else { throw CoffeeError("Claude's answer didn't parse.") }

        let ratio = facts.espresso_dose > 0 && facts.espresso_yield > 0
            ? ((facts.espresso_yield / facts.espresso_dose) * 100).rounded() / 100 : nil
        return Bag(roaster: facts.roaster, coffee: facts.coffee, origin: facts.origin,
                   process: Processing(rawValue: facts.process) ?? .unknown, roast: Roast(rawValue: facts.roast) ?? .light,
                   decaf: facts.decaf, variety: facts.variety.isEmpty ? nil : facts.variety,
                   tasting: facts.tasting.isEmpty ? nil : facts.tasting, ratio: ratio)
    }
}

/// The API key comes from the login keychain (service `coffee`, account `anthropic-api-key`),
/// then ANTHROPIC_API_KEY, then an `ant auth login` profile.
enum Credentials {
    case key(String), token(String)

    static func find() throws -> Credentials {
        for service in ["coffee", "dial"] {
            if let k = run("/usr/bin/security", ["find-generic-password", "-s", service, "-a", "anthropic-api-key", "-w"]) { return .key(k) }
        }
        if let k = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !k.isEmpty { return .key(k) }
        for ant in ["/opt/homebrew/bin/ant", "/usr/local/bin/ant", NSHomeDirectory() + "/.local/bin/ant"]
        where FileManager.default.isExecutableFile(atPath: ant) {
            if let t = run(ant, ["auth", "print-credentials", "--access-token"]) { return .token(t) }
        }
        throw CoffeeError("No Anthropic API key. Add one to the keychain under service \"coffee\", account \"anthropic-api-key\".")
    }

    /// Reading through /usr/bin/security avoids a keychain prompt after every ad-hoc rebuild.
    static func run(_ path: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let s = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return p.terminationStatus == 0 && !s.isEmpty ? s : nil
    }
}
