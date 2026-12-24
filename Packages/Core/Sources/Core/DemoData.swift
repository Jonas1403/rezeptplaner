import SwiftData

public enum DemoData {
    @MainActor
    public static func insert(into context: ModelContext) {
        let soup = RecipeDraft(
            title: "Tomatensuppe",
            servings: 4,
            ingredients: [
                Ingredient(name: "Tomaten", amount: 800, unit: .gram),
                Ingredient(name: "Zwiebel", amount: 1, unit: .piece),
                Ingredient(name: "Gemüsebrühe", amount: 500, unit: .milliliter),
            ],
            steps: [
                RecipeStep(text: "Zwiebel und Tomaten grob schneiden."),
                RecipeStep(text: "Mit der Brühe weich kochen.", timerSeconds: 900),
                RecipeStep(text: "Fein pürieren und abschmecken."),
            ]
        )
        context.insert(Recipe(draft: soup))
    }
}
