import Core
import Foundation
import Testing
@testable import Planner

@Suite struct ShoppingListTests {
    private func meal(
        _ ingredients: Ingredient...,
        title: String = "Testgericht",
        servings: Int = 2,
        planned: Int = 2
    ) -> MealRequirement {
        MealRequirement(
            recipeTitle: title,
            recipeServings: servings,
            plannedServings: planned,
            ingredients: ingredients
        )
    }

    @Test func mergesSpellingAndNumber() throws {
        let items = ShoppingListBuilder.items(for: [
            meal(Ingredient(name: " zwiebel ", amount: 1, unit: .piece)),
            meal(Ingredient(name: "Zwiebeln", amount: 2)),
        ])
        #expect(items.count == 1)
        let item = try #require(items.first)
        #expect(item.name == "Zwiebeln")
        #expect(item.itemKey == "zwiebel|count")
        #expect(item.amount == 3)
        #expect(item.quantityText == "3 Stk.")
    }

    @Test func scalesToPlannedServings() {
        let items = ShoppingListBuilder.items(for: [
            meal(Ingredient(name: "Tomaten", amount: 800, unit: .gram), title: "Suppe", servings: 4, planned: 2),
            meal(Ingredient(name: "Tomaten", amount: 0.5, unit: .kilogram), title: "Ofengemüse", servings: 2, planned: 4),
        ])
        #expect(items.map(\.amount) == [1400])
        #expect(items.first?.quantityText == "1,4 kg")
        #expect(items.first?.recipeTitles == ["Ofengemüse", "Suppe"])
    }

    @Test func convertsVolumes() {
        let items = ShoppingListBuilder.items(for: [
            meal(
                Ingredient(name: "Milch", amount: 0.5, unit: .liter),
                Ingredient(name: "Milch", amount: 100, unit: .milliliter),
                Ingredient(name: "Milch", amount: 2, unit: .tablespoon),
                Ingredient(name: "Milch", amount: 1, unit: .teaspoon)
            ),
        ])
        #expect(items.map(\.amount) == [635])
        #expect(items.first?.quantityText == "635 ml")
    }

    @Test func spoonsStaySpoons() {
        let items = ShoppingListBuilder.items(for: [
            meal(
                Ingredient(name: "Currypulver", amount: 2, unit: .teaspoon),
                Ingredient(name: "Olivenöl", amount: 1, unit: .tablespoon),
                Ingredient(name: "Olivenöl", amount: 1.5, unit: .teaspoon)
            ),
        ])
        #expect(items.map(\.quantityText) == ["2 TL", "1½ EL"])
    }

    @Test func keepsMassVolumeAndCountApart() {
        let items = ShoppingListBuilder.items(for: [
            meal(
                Ingredient(name: "Joghurt", amount: 200, unit: .gram),
                Ingredient(name: "Joghurt", amount: 200, unit: .milliliter),
                Ingredient(name: "Joghurt", amount: 1, unit: .piece),
                Ingredient(name: "Joghurt")
            ),
        ])
        #expect(Set(items.map(\.itemKey)) == [
            "joghurt|mass", "joghurt|volume", "joghurt|count", "joghurt|unspecified",
        ])
    }

    @Test func mergesIngredientsWithoutAmount() {
        let items = ShoppingListBuilder.items(for: [
            meal(Ingredient(name: "Salz"), title: "A"),
            meal(Ingredient(name: "salz", amount: 0, unit: .pinch), title: "B"),
            meal(Ingredient(name: "  "), title: "B"),
        ])
        #expect(items.count == 1)
        #expect(items.first?.name == "Salz")
        #expect(items.first?.amount == nil)
        #expect(items.first?.quantityText == nil)
        #expect(items.first?.recipeTitles == ["A", "B"])
    }

    @Test func keyDoesNotDependOnOrderOrUnit() {
        let first = meal(Ingredient(name: "Eier", amount: 2), Ingredient(name: "Mehl", amount: 1, unit: .kilogram), title: "A")
        let second = meal(Ingredient(name: "Ei", amount: 1, unit: .piece), Ingredient(name: "Mehl", amount: 5, unit: .gram), title: "B")
        let forward = ShoppingListBuilder.items(for: [first, second])
        #expect(forward == ShoppingListBuilder.items(for: [second, first]))
        #expect(forward.map(\.itemKey) == ["ei|count", "mehl|mass"])
    }

    @Test(arguments: [
        ("Kirschtomaten", "Kirschtomate"),
        ("Walnüsse", "Walnuss"),
        ("rote  Zwiebeln", "Rote Zwiebel"),
        ("Knoblauchzehen", "Knoblauchzehe"),
    ])
    func sameIngredient(lhs: String, rhs: String) {
        #expect(IngredientNameKey.make(lhs) == IngredientNameKey.make(rhs))
    }

    @Test(arguments: [
        ("Kräuter", "Kraut"),
        ("Tomaten", "Tomatenmark"),
        ("Tomaten", "Kirschtomaten"),
        ("Oliven", "Olivenöl"),
        ("Zwiebeln", "Frühlingszwiebeln"),
        ("Reis", "Eis"),
        ("Butter", "Buttermilch"),
    ])
    func differentIngredient(lhs: String, rhs: String) {
        #expect(IngredientNameKey.make(lhs) != IngredientNameKey.make(rhs))
    }

    @Test func emptyPlanGivesEmptyList() {
        #expect(ShoppingListBuilder.items(for: []).isEmpty)
    }

    @Test func sharedTextListsOneItemPerLine() throws {
        let calendar = try testCalendar()
        let week = PlanWeek(containing: try testDate(2026, 12, 24, in: calendar), calendar: calendar)
        let items = ShoppingListBuilder.items(for: [
            meal(Ingredient(name: "Tomaten", amount: 800, unit: .gram), Ingredient(name: "Salz")),
        ])
        let text = ShoppingListText.make(week: week, items: items, manualNames: ["Spülmittel"])
        let lines = text.split(separator: "\n").dropFirst().map(String.init)
        #expect(lines == ["- Salz", "- 800 g Tomaten", "- Spülmittel"])
    }
}
