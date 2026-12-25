import Core
import Testing
@testable import Importer

@Suite struct ModelResultValidatorTests {
    private let source = """
        Haferkekse
        150 g Haferflocken
        1 Ei
        Zucker
        Alles verrühren und 12 Minuten backen.
        """

    private func model(ingredients: [String], steps: [String] = ["Alles verrühren und 12 Minuten backen."], servings: Int? = nil) -> ModelRecipe {
        ModelRecipe(title: "Haferkekse", servings: servings, ingredients: ingredients, steps: steps)
    }

    @Test func acceptsGroundedResult() throws {
        let recipe = try #require(ModelResultValidator.validate(model(ingredients: ["150 g Haferflocken", "1 Ei"]), against: source))
        #expect(recipe.ingredients.map(\.amount) == [150, 1])
        #expect(recipe.steps.first?.timerSeconds == 720)
    }

    @Test func removesInventedAmountsAndIngredients() throws {
        let recipe = try #require(ModelResultValidator.validate(
            model(ingredients: ["150 g Zucker", "2 Haferflocken", "100 g Schokolade"], servings: 4), against: source
        ))
        #expect(recipe.ingredients.map(\.name) == ["Zucker", "Haferflocken"])
        #expect(recipe.ingredients.allSatisfy { $0.amount == nil && $0.unit == nil })
        #expect(recipe.servings == nil)
    }

    @Test(arguments: ["Alles verrühren und 25 Minuten backen.", "Schokolade schmelzen, Kekse eintauchen, trocknen lassen."])
    func rejectsInventedSteps(step: String) {
        #expect(ModelResultValidator.validate(model(ingredients: ["1 Ei"], steps: [step]), against: source) == nil)
    }
}
