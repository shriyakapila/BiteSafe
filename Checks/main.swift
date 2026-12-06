import Foundation
let all = Set(Allergen.allCases.map(\.rawValue))
let mixed = Analyzer.findings("May contain almond and whey. Served with tofu.", selected: all, custom: "")
precondition(mixed.map(\.category) == ["Milk", "Tree Nuts", "Soy"])
precondition(mixed[0].context == "Possible cross-contact wording")
precondition(Analyzer.findings("eggplant and nutmeg", selected: all, custom: "").isEmpty)
precondition(Analyzer.findings("Kiwi-fruit, whey", selected: [], custom: "kiwi fruit").map(\.category) == ["kiwi fruit"])
precondition(Analyzer.findings("milk-free", selected: all, custom: "").count == 1)
print("Analyzer checks passed")
let dairyCases: [(String, Bool)] = [
    ("Broccoli, feta and avocado on a bed of quinoa", true),
    ("Chargrilled chicken, Grana Padano, and hearty grains", true),
    ("gluten-free pasta with feta", true),
    ("vegan feta and tomato", false),
    ("non-dairy feta", false),
    ("plant-based feta", false),
    ("Feta-style crumbles", false),
    ("vegan feta, served with shaved Parmesan", true),
    ("granadilla and padano beans", false)
]
for (text, expected) in dairyCases {
    let hits = Analyzer.findings(text, selected: ["milk"], custom: "")
    precondition(!hits.isEmpty == expected, text)
}
precondition(Analyzer.findings("feta and Grana Padano", selected: [], custom: "").isEmpty)
print("Dairy name regression checks passed")
