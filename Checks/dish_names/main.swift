import Foundation
let dessert: Set<String> = ["milk", "egg", "wheat"]
precondition(RiskModel.dishNameAlerts("FAMOUS\nTRES LECHES.....") == dessert)
precondition(RiskModel.dishNameAlerts("House made three milk cake") == dessert)
for modified in ["Vegan tres leches", "Tres leches – gluten-free", "Tres leches latte",
                 "Coffee with tres leches syrup", "Almond milk cappuccino", "Burrito bowl"] {
    precondition(RiskModel.dishNameAlerts(modified).isEmpty, modified)
}
precondition(RiskModel.dishNameAlerts("Caramel macchiato") == ["milk"])
precondition(RiskModel.dishNameAlerts("Breakfast burrito") == ["wheat"])
let menu = try RiskModel(url: URL(fileURLWithPath:CommandLine.arguments[1]))
precondition(menu.menuAlerts(for:"Famous tres leches",selected:["egg"],evidence:nil) == ["egg"])
print("Dish-name, substitution, and allergy filter checks passed.")
