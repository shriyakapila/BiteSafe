import Foundation

struct RiskModel {
    struct Fallback: Decodable {
        let weights: [String: Double]
        let bias: Double
    }

    struct Head: Decodable {
        let fallback: Fallback?
        let promotionMargin: Double?
        let bias: Double
        let weights: [String: Double]
    }

    let heads: [String: Head]
    init(url: URL) throws {
        heads = try JSONDecoder().decode([String: Head].self, from: Data(contentsOf: url))
    }
    static let bundled = Bundle.main.url(forResource: "model", withExtension: "json")
        .flatMap { try? RiskModel(url: $0) }

    static let menu = Bundle.main.url(forResource: "menu-model", withExtension: "json")
        .flatMap { try? RiskModel(url: $0) }

    static let menuEvidence = Bundle.main.url(forResource: "menu-evidence", withExtension: "json")
        .flatMap { try? RiskModel(url: $0) }

    func menuAlerts(for text: String, selected: Set<String>, evidence: RiskModel?) -> Set<String> {
        let candidates = alerts(for: text, selected: selected, minimum: [
            "Crustacean shellfish": 0.83460826, "milk": 0.15068974, "soy": 0.02, "wheat": 0.02, "egg": 0.02
        ])
        let supported = evidence.map { model in
            candidates.subtracting(model.heads.keys).union(model.alerts(for: text, selected: candidates))
        } ?? candidates
        let words = Set(Analyzer.tokens(text))
        let namedSources: [String: Set<String>] = [
            "fish": ["pollock", "trout", "haddock", "mackerel", "sardine", "sardines", "mahi", "flounder", "halibut", "tilapia", "grouper", "barramundi"],
            "Crustacean shellfish": ["langoustine", "langoustines", "crawfish"],
            "wheat": ["seitan", "orzo", "linguini", "linguine", "pappardelle", "flatbread", "breaded", "cheeseburger"],
            "milk": ["halloumi", "mozzarella", "pecorino", "mascarpone", "ricotta", "paneer", "queso", "alfredo", "cheeseburger", "cheesesticks"]
        ]
        let qualified = !words.isDisjoint(with: ["vegan", "plant", "free", "alternative"])
        let named = selected.filter { category in
            guard let sources = namedSources[category], !(category == "milk" && qualified) else { return false }
            if category == "wheat" && (words.contains("gluten") || words.contains("free")) { return false }
            return !words.isDisjoint(with: sources)
        }
        // A high score from the restaurant model can recover a missed declaration.
        let recovered = evidence?.alerts(for: text, selected: selected, promotionsOnly: true) ?? []
        // The promotion intercept is a prior. Require supporting dish vocabulary.
        let tokens = Analyzer.tokens(text)
        let features = Set(tokens + zip(tokens, tokens.dropFirst()).map { $0 + " " + $1 })
        let supportedPromotions = recovered.filter { category in
            guard let head = evidence?.heads[category] else { return false }
            return features.contains { (head.weights[$0] ?? 0) > 0 }
        }
        var result = supported.union(named).union(supportedPromotions)
        // Menu boards often omit spaces between words or confuse B with 8.
        // Use common standard preparations only for inferred menu warnings.
        let name = text.lowercased().replacingOccurrences(of: "8", with: "b")
        let joined = Analyzer.tokens(name).joined()
        let bun = ["burger", "hotdog", "cheesedog", "bacondog"].contains { joined.contains($0) }
        let modified = ["lettucewrap", "protein style", "bunless", "gluten free", "gluten-free", "without bun", "no bun"].contains { name.contains($0) || joined.contains($0.replacingOccurrences(of: " ", with: "")) }
        if bun && !modified && selected.contains("wheat") { result.insert("wheat") }
        if joined.contains("cheeseburger") && !qualified && selected.contains("milk") { result.insert("milk") }
        // Recipe clues supplement the printed ingredients. Keep inferred
        // alerts distinct from a restaurant declaration in the UI.
        let normalized = Analyzer.tokens(text).map { $0 == "chickenl" ? "chicken" : $0 }
        let dish = " " + normalized.joined(separator: " ") + " "
        let ingredientClues: [(String, [String])] = [
            ("chow mein", ["wheat", "soy"]), ("lo mein", ["wheat", "soy"]),
            ("teriyaki", ["soy"]), ("kung pao", ["soy", "peanut"]),
            ("fried rice", ["egg"]), ("egg roll", ["wheat"]),
            ("rangoon", ["wheat"]),
            ("rangoons", ["wheat"]), ("orange chicken", ["egg", "wheat"]),
            ("frozen custard", ["egg", "milk"]), ("vanilla custard", ["egg", "milk"]),
            ("chocolate custard", ["egg", "milk"])
        ]
        if !qualified && !words.contains("without") && !words.contains("no") {
            for (phrase, allergens) in ingredientClues where dish.contains(" " + phrase + " ") {
                result.formUnion(selected.intersection(allergens))
            }
        }
        result.formUnion(Self.dishNameAlerts(text).intersection(selected))
        return result
    }

    // These are preparation-dependent recipe clues for the menu's inferred-warning section.
    static func dishNameAlerts(_ text: String) -> Set<String> {
        let tokens = Analyzer.tokens(text)
        let modifiers: Set<String> = ["vegan", "plant", "plantbased", "alternative", "substitute",
            "free", "glutenfree", "without", "no", "non", "nondairy", "dairyless", "eggless", "flourless",
            "oat", "oatmilk", "almond", "almondmilk", "coconut", "coconutmilk", "soy", "soymilk"]
        guard modifiers.isDisjoint(with: tokens) else { return [] }

        let lines = text.split(whereSeparator: \.isNewline)
        let title = lines.prefix(3).flatMap { Analyzer.tokens(String($0)) }.prefix(10)
        let phrase = " " + title.joined(separator: " ") + " "
        let drinks = [" caffe latte ", " caffè latte ", " vanilla latte ", " chai latte ",
                      " cappuccino ", " flat white ", " caramel macchiato ", " white chocolate mocha "]
        if drinks.contains(where: { phrase.contains($0) }) { return ["milk"] }

        let descriptors: Set<String> = ["famous", "classic", "traditional", "homemade", "house", "made", "the"]
        let core = title.drop(while: { descriptors.contains($0) || Int($0) != nil })
        let dessert = core.starts(with: ["tres", "leches"]) || core.starts(with: ["three", "milk", "cake"])
        let variants: Set<String> = ["latte", "coffee", "frappe", "ice", "shake", "flan", "pudding", "syrup", "flavored", "flavoured"]
        if dessert && variants.isDisjoint(with: title) { return ["milk", "egg", "wheat"] }

        let alternatives: Set<String> = ["bowl", "bowls", "unwrapped", "naked", "bunless", "lettuce", "corn", "salad"]
        if title.contains("burrito") && alternatives.isDisjoint(with: tokens) { return ["wheat"] }
        if title.contains("croissant") { return ["milk", "wheat"] }
        if title.contains("cheesecake") && variants.isDisjoint(with: title) { return ["milk", "egg"] }
        return []
    }

    func alerts(for text: String, selected: Set<String>, minimum: [String: Double] = [:], promotionsOnly: Bool = false) -> Set<String> {
        let words = text.lowercased().components(separatedBy: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz").inverted).filter { !$0.isEmpty }
        guard !words.isEmpty else { return [] }
        let features = Set(words + zip(words, words.dropFirst()).map { $0 + " " + $1 })
        return Set(selected.filter { category in
            guard let head = heads[category] else { return false }
            if promotionsOnly && head.promotionMargin == nil { return false }
            let threshold = promotionsOnly ? (head.promotionMargin ?? .infinity) : (minimum[category] ?? 0)
            if features.reduce(head.bias, { $0 + (head.weights[$1] ?? 0) }) >= threshold { return true }
            guard !promotionsOnly, let fallback = head.fallback else { return false }
            return features.reduce(fallback.bias) { $0 + (fallback.weights[$1] ?? 0) } >= 0
        })
    }
}
import Foundation

struct RestaurantGuides: Decodable {
    let guides: [String: [String: [String]]]
    static let bundled: RestaurantGuides? = {
        guard let url = Bundle.main.url(forResource: "restaurant-guides", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }()
    private func words(_ text: String) -> [String] {
        Analyzer.tokens(text.folding(options: .diacriticInsensitive, locale: nil))
    }
    func matched(_ text: String, restaurant: String) -> (name: String, allergens: [String])? {
        guard let entries = guides[restaurant] else { return nil }
        let excluded: Set<String> = ["cal", "cals", "calories", "kcal", "double", "single", "regular", "medium", "large", "small"]
        let lines = text.components(separatedBy: .newlines).map { line in
            words(line).filter { $0.contains(where: { $0.isLetter }) && !excluded.contains($0) }
        }.filter { !$0.isEmpty }
        guard let first = lines.first, lines.count <= 4 else { return nil }
        let modifiers: Set<String> = ["no","without","extra","substitute","free","vegan","instead","add"]
        guard modifiers.isDisjoint(with: lines.flatMap { $0 }) else { return nil }
        // Permit numbers and price/calorie lines below a dish name. Never
        // silently pick the first recognizable dish from a multi-item photo.
        let candidates = [lines.flatMap { $0 }.joined(), first.joined()]
        func distance(_ a: [Character], _ b: [Character]) -> Int {
            var row = Array(0...b.count)
            for (i, x) in a.enumerated() {
                var next = [i + 1]
                for (j, y) in b.enumerated() {
                    next.append(min(row[j+1]+1, next[j]+1, row[j]+(x == y ? 0 : 1)))
                }
                row = next
            }
            return row[b.count]
        }
        let tail = lines.dropFirst().flatMap { $0 }
        let tailIsLayout = tail.allSatisfy { $0.count <= 2 || ["meal","sandwich","price","only","cal","doubl"].contains($0) }
        let inputs = tailIsLayout ? candidates : [candidates[0]]
        var hits = [(String, [String], Int)]()
        for (name, allergens) in entries {
            let key = name.replacingOccurrences(of: " ", with: "")
            let limit = min(2, key.count / 8)
            for value in inputs where abs(value.count-key.count) <= limit {
                let edits = distance(Array(key), Array(value))
                if edits <= limit { hits.append((name, allergens, edits)); break }
            }
        }
        let sorted = hits.sorted { $0.2 < $1.2 }
        guard let best = sorted.first, sorted.dropFirst().first?.2 != best.2 else { return nil }
        return (best.0, best.1)
    }
}

extension RiskModel {
    // No-guide recipe warnings are inferences. Preserve direct declarations independently.
    static func noGuideWarnings(primary: String, secondary: String, selected: Set<String>,
                                predicted: Set<String>) -> Set<String> {
        let reads = [primary, secondary].map { $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased() }
        let words = Set(reads.flatMap(Analyzer.tokens))
        var result = predicted
        let excluded: Set<String> = ["vegan","substitute","without","free","alternative","bunless","nondairy","optional"]
        guard excluded.isDisjoint(with: words) else { return result.intersection(selected) }
        let sources: [(String, Set<String>)] = [
            ("milk", ["milk","cheddar","gouda","swiss","parmesan","pecorino","mozzarella","cheese","buttermilk","parfait","cappuccino","latte","cheesecake","alfredo","queso","ricotta","mascarpone"]),
            ("egg", ["eggs","egg","omelet","omelets","omelette","omelettes","mayonnaise","aioli"]),
            ("wheat", ["wheat","bagel","bagels","baguette","ciabatta","focaccia","pancake","pancakes","waffle","waffles","croissant","biscuit","biscuits","linguine","spaghetti","fettuccine","lasagna","ravioli","rigatoni","penne","macaroni","breaded"]),
            ("Crustacean shellfish", ["prawn","prawns","shrimp","lobster","crab","crawfish"]),
            ("fish", ["fish","catfish","salmon","cod","tilapia","anchovies","pollock","haddock","tuna"]),
            ("soy", ["soy","soya","soybean","tofu","miso","edamame","tamari"]),
            ("peanut", ["peanut","peanuts"]),
            ("Tree nuts", ["pecan","pecans","walnut","walnuts","almond","almonds","cashew","cashews","hazelnut","hazelnuts","pistachio","pistachios"]),
            ("sesame", ["sesame","tahini","benne"])
        ]
        let dairyAlternative = !words.isDisjoint(with: ["oat","oatmilk","coconut","coconutmilk","soymilk","almondmilk","soy","almond"])
        for (category, terms) in sources where !terms.isDisjoint(with: words) {
            if category == "milk" && dairyAlternative { continue }
            if category == "Tree nuts" && !words.isDisjoint(with: ["coffee","roast","flavor","flavored","flavour","flavoured"]) { continue }
            result.insert(category)
        }
        let phrases = reads.map { " " + Analyzer.tokens($0).joined(separator: " ") + " " }
        func contains(_ phrase: String) -> Bool { phrases.contains { $0.contains(" " + phrase + " ") } }
        if !dairyAlternative && (contains("ice cream") || contains("sweet cream") || contains("flat white")) { result.insert("milk") }
        if contains("french toast") { result.formUnion(["egg","wheat"]) }
        if contains("buttermilk pancakes") || contains("buttermilk waffle") { result.formUnion(["egg","milk","wheat"]) }
        // Keep every prior warning when the alternate reader recovers another clue.
        if !dairyAlternative && !words.isDisjoint(with: ["biscuit","waffle"]) { result.insert("milk") }
        if words.contains("waffle") { result.insert("egg") }
        if words.contains("sandwich") && words.isDisjoint(with: ["lettuce","flourless","unwrapped","rice"]) { result.insert("wheat") }
        return result.intersection(selected)
    }
}
