import Core
import Foundation
import SwiftData
import Testing
@testable import Planner

@Suite struct RecipeEditDraftTests {
    @Test(arguments: [
        ("1,5", 1.5),
        (" 250 ", 250),
        ("1.5", 1.5),
        ("1.500", 1500),
        ("0.125", 0.125),
        ("1.234,5", 1234.5),
        ("½", 0.5),
        ("1½", 1.5),
        ("1 1/2", 1.5),
        ("3/4", 0.75),
    ] as [(String, Double)])
    func parsesNumbers(text: String, expected: Double) {
        #expect(GermanNumber.parse(text) == expected)
    }

    @Test(arguments: ["", "abc", "-1", "1/0", "1,2,3", ",", ".", "1 2", "1e5", "1/2/3"])
    func rejectsInvalidNumbers(text: String) {
        #expect(GermanNumber.parse(text) == nil)
    }

    private func makeDraft(ingredients: [Ingredient] = [], steps: [RecipeStep] = []) -> RecipeEditDraft {
        RecipeEditDraft(title: "Suppe", servings: 2, ingredients: ingredients, steps: steps)
    }

    @Test func unchangedDraftKeepsExactValues() {
        let ingredients = [
            Ingredient(name: "Milch", amount: 1.0 / 3.0, unit: .liter),
            Ingredient(name: "Salz"),
        ]
        let steps = [
            RecipeStep(text: "Rühren", timerSeconds: 100, thermo: ThermoStep(seconds: 60)),
            RecipeStep(text: "Servieren"),
        ]
        let draft = makeDraft(ingredients: ingredients, steps: steps)
        #expect(draft.ingredients[0].amount.text == "0,333")
        #expect(draft.savedIngredients == ingredients)
        #expect(draft.savedSteps == steps)
        #expect(draft.canSave)
    }

    @Test func titleIsRequired() {
        var draft = makeDraft()
        draft.title = "  \n"
        #expect(!draft.canSave)
        draft.title = "Rote\nSuppe "
        #expect(draft.canSave)
        #expect(draft.savedTitle == "Rote Suppe")
    }

    @Test func dropsEmptyRowsAndReportsIncompleteOnes() {
        var draft = makeDraft()
        draft.ingredients.append(RecipeEditDraft.IngredientField())
        draft.steps.append(RecipeEditDraft.StepField())
        #expect(draft.canSave)
        #expect(draft.savedIngredients.isEmpty)
        #expect(draft.savedSteps.isEmpty)

        draft.ingredients[0].amount.text = "2"
        #expect(!draft.canSave)
        draft.ingredients[0].name = "Eier"
        #expect(draft.canSave)
        draft.ingredients[0].amount.text = "zwei"
        #expect(!draft.canSave)
    }

    @Test func timerIsEnteredInMinutes() {
        var draft = makeDraft(steps: [RecipeStep(text: "Kochen")])
        draft.steps[0].timer.text = "1,5"
        #expect(draft.savedSteps[0].timerSeconds == 90)
        draft.steps[0].timer.text = ""
        #expect(draft.savedSteps[0].timerSeconds == nil)
        draft.steps[0].timer.text = "99999999999999999999"
        #expect(!draft.canSave)
        #expect(draft.savedSteps[0].timerSeconds == nil)
    }

    @MainActor
    @Test func recipeChangesOnlyOnApply() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let recipe = Recipe(draft: RecipeDraft(title: "Alt", servings: 2))
        container.mainContext.insert(recipe)

        var draft = RecipeEditDraft(recipe)
        draft.title = " Neu "
        draft.servings = 3
        #expect(recipe.title == "Alt")
        draft.apply(to: recipe)
        #expect(recipe.title == "Neu")
        #expect(recipe.servings == 3)
    }
}
