import Foundation

enum Allergen: String, CaseIterable, Identifiable {
    case milk, egg, fish, shellfish = "Crustacean shellfish", nuts = "Tree nuts", peanut, wheat, soy, sesame
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var terms: [String] {
        switch self {
        case .milk: return ["milk", "whey", "casein", "cream", "butter", "cheese", "yogurt", "ghee"]
        case .egg: return ["egg", "eggs", "albumen", "mayonnaise"]
        case .fish: return ["fish", "cod", "salmon", "tuna", "anchovy", "anchovies"]
        case .shellfish: return ["shrimp", "prawn", "prawns", "crab", "lobster", "crayfish"]
        case .nuts: return ["tree nuts", "almond", "almonds", "cashew", "cashews", "walnut", "walnuts", "pecan", "pecans", "pistachio", "pistachios", "hazelnut", "hazelnuts", "macadamia", "brazil nuts"]
        case .peanut: return ["peanut", "peanuts", "groundnut", "groundnuts"]
        case .wheat: return ["wheat", "semolina", "durum", "spelt", "bulgur"]
        case .soy: return ["soy", "soya", "soybean", "soybeans", "tofu", "edamame", "tempeh"]
        case .sesame: return ["sesame", "tahini", "benne"]
        }
    }
}

struct Finding: Identifiable {
    let category: String
    let evidence: String
    let context: String
    var id: String { category + "|" + evidence }
}

// A nearest-example text classifier labels the context around a match.
// It never suppresses ingredient evidence or makes a safety decision.
enum Analyzer {
    static let examples = [
        ("Possible cross-contact wording", "may contain traces of"),
        ("Possible cross-contact wording", "made on shared equipment"),
        ("Possible cross-contact wording", "processed in a facility that also processes"),
        ("Ingredient wording", "ingredients contains made with served with")
    ]
    static func tokens(_ value: String) -> [String] {
        value.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
    // Match named cheeses as ingredients. Local qualifiers apply to that mention only.
    private static func mentionsDairyCheese(_ words: [String]) -> Bool {
        let cheeses: Set<String> = ["feta", "parmesan", "cheddar", "pecorino", "mascarpone",
                                    "ricotta", "paneer", "halloumi", "mozzarella"]
        for index in words.indices {
            let granaPadano = words[index] == "grana" && words.dropFirst(index + 1).first == "padano"
            guard cheeses.contains(words[index]) || granaPadano else { continue }
            let before = words[..<index]
            let after = words.dropFirst(index + (granaPadano ? 2 : 1))
            let qualifiers = [["vegan"], ["nondairy"], ["non", "dairy"], ["plant", "based"], ["dairy", "free"]]
            if qualifiers.contains(where: { before.suffix($0.count).elementsEqual($0) }) { continue }
            if let suffix = after.first, ["style", "alternative", "substitute", "flavoured", "flavored"].contains(suffix) { continue }
            return true
        }
        return false
    }

    static func findings(_ text: String, selected: Set<String>, custom: String) -> [Finding] {
        var filters = Allergen.allCases.filter { selected.contains($0.rawValue) }.map { ($0.label, $0.terms) }
        filters += custom.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !tokens($0).isEmpty }.map { ($0, [$0]) }
        var seen = Set<String>()
        var output = [Finding]()
        for line in text.components(separatedBy: CharacterSet(charactersIn: ".;\n")) {
            let evidence = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let words = tokens(evidence)
            let normalized = " " + words.joined(separator: " ") + " "
            let vocabulary = Set(words)
            var context = "Mention to review"
            var best = 0.0
            for (label, example) in examples {
                let reference = Set(tokens(example))
                let score = Double(vocabulary.intersection(reference).count) / Double(reference.count)
                if score >= 0.25 && score > best { context = label; best = score }
            }
            if selected.contains(Allergen.milk.rawValue), mentionsDairyCheese(words) {
                let hit = Finding(category: Allergen.milk.label, evidence: evidence, context: context)
                if seen.insert(hit.id.lowercased()).inserted { output.append(hit) }
            }
            for (category, terms) in filters where terms.contains(where: {
                normalized.contains(" " + tokens($0).joined(separator: " ") + " ")
            }) {
                let hit = Finding(category: category, evidence: evidence, context: context)
                if seen.insert(hit.id.lowercased()).inserted { output.append(hit) }
            }
        }
        return output
    }
}

/// A prompt requests missing preparation information. It never declares an allergen.
struct IngredientQuestion: Identifiable {
    let allergen: Allergen
    let component: String?
    var id: String { allergen.rawValue }
    var wording: String {
        let name = allergen.rawValue.lowercased()
        if let component {
            return "Does this dish contain \(name), including in \(component)?"
        }
        return "Does the standard preparation of this dish contain \(name)?"
    }

    static func questions(text: String, selected: Set<String>, mentioned: Set<String>,
                          inferred: Set<String>, hasGuideMatch: Bool) -> [IngredientQuestion] {
        guard !hasGuideMatch else { return [] }
        let tokens = Set(Analyzer.tokens(text))
        guard tokens.contains(where: { $0.count > 1 && $0.contains(where: { $0.isLetter }) }) else { return [] }
        let components: [(String, Set<String>, Set<Allergen>)] = [
            ("the breading or batter", ["breaded","battered","tempura","fried","panko"], [.milk,.egg,.wheat]),
            ("the cooking fat or seasoning", ["seasoned","grilled","roasted","mashed","sauteed","sautéed"], [.milk,.soy]),
            ("the sauce or dressing", ["sauce","dressing","aioli","slaw","caesar","marinade","glaze"], [.milk,.egg,.soy,.wheat]),
            ("the soup or stock", ["soup","broth","bisque","chowder","stock"], [.milk,.wheat,.fish,.shellfish,.soy]),
            ("the dough or batter", ["pancakes","waffle","waffles","crepes","bread","bun","biscuit","roll"], [.wheat,.milk,.egg]),
            ("the filling or topping", ["dessert","cheesecake","brownie","cookies","sundae"], [.milk,.egg,.nuts,.peanut]),
            ("the noodles or sauce", ["pasta","noodles","linguini","linguine","alfredo","spaghetti"], [.wheat,.egg,.milk]),
            ("the seasoning or garnish", ["hummus","teriyaki","sesame","shawarma"], [.sesame,.soy])
        ]
        return Allergen.allCases.compactMap { allergen in
            guard selected.contains(allergen.rawValue), !mentioned.contains(allergen.rawValue) else { return nil }
            let match = components.first { !$0.1.isDisjoint(with: tokens) && $0.2.contains(allergen) }
            guard match != nil || inferred.contains(allergen.rawValue) else { return nil }
            return IngredientQuestion(allergen: allergen, component: match?.0)
        }
    }
}

enum StaffAnswer: String, CaseIterable {
    case contains = "Contains ingredient"
    case absent = "Staff reports absent"
    case unknown = "Couldn’t verify"
}
