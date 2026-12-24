import Foundation
import SwiftData

/// Selbst geschriebene Beispielrezepte für Screenshots und Tests.
public enum DemoData {
    @MainActor
    public static func insert(into context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let recipes = drafts.enumerated().map { index, draft in
            Recipe(draft: draft, createdAt: now.addingTimeInterval(Double(-index * 60)))
        }
        recipes.forEach(context.insert)

        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return }
        for (offset, recipeIndex, servings) in [(0, 0, 4), (1, 1, 2), (3, 2, 2), (3, 0, 2)] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: week.start) else { continue }
            context.insert(PlannedMeal(day: day, servings: servings, recipe: recipes[recipeIndex]))
        }
        context.insert(ManualShoppingItem(name: "Spülmittel"))
    }

    public static let drafts: [RecipeDraft] = [
        RecipeDraft(
            title: "Tomatensuppe",
            servings: 4,
            ingredients: [
                Ingredient(name: "Tomaten", amount: 800, unit: .gram),
                Ingredient(name: "Zwiebel", amount: 1, unit: .piece),
                Ingredient(name: "Gemüsebrühe", amount: 500, unit: .milliliter),
                Ingredient(name: "Olivenöl", amount: 2, unit: .tablespoon),
                Ingredient(name: "Salz"),
            ],
            steps: [
                RecipeStep(text: "Zwiebel und Tomaten grob schneiden."),
                RecipeStep(text: "Alles mit der Brühe 15 Minuten weich kochen.", timerSeconds: 900),
                RecipeStep(text: "Die Suppe fein pürieren und mit Salz abschmecken."),
            ]
        ),
        RecipeDraft(
            title: "Cremiges Kichererbsen-Curry mit Spinat",
            servings: 2,
            ingredients: [
                Ingredient(name: "Kichererbsen", amount: 400, unit: .gram),
                Ingredient(name: "Kokosmilch", amount: 0.4, unit: .liter),
                Ingredient(name: "Zwiebel", amount: 1, unit: .piece),
                Ingredient(name: "Spinat", amount: 200, unit: .gram),
                Ingredient(name: "Currypulver", amount: 2, unit: .teaspoon),
                Ingredient(name: "Olivenöl", amount: 1, unit: .tablespoon),
            ],
            steps: [
                RecipeStep(text: "Zwiebel fein hacken und im Öl 5 Minuten glasig dünsten.", timerSeconds: 300),
                RecipeStep(text: "Currypulver kurz mitrösten, dann Kokosmilch und Kichererbsen zugeben."),
                RecipeStep(text: "12 Minuten sanft köcheln lassen und dabei gelegentlich umrühren.", timerSeconds: 720),
                RecipeStep(text: "Spinat unterheben und zusammenfallen lassen."),
            ]
        ),
        RecipeDraft(
            title: "Ofengemüse",
            servings: 2,
            ingredients: [
                Ingredient(name: "Kartoffeln", amount: 0.5, unit: .kilogram),
                Ingredient(name: "Karotten", amount: 300, unit: .gram),
                Ingredient(name: "Tomaten", amount: 250, unit: .gram),
                Ingredient(name: "Olivenöl", amount: 3, unit: .tablespoon),
            ],
            steps: [
                RecipeStep(text: "Ofen auf 200 °C Ober-/Unterhitze vorheizen."),
                RecipeStep(text: "Gemüse in Stücke schneiden und mit dem Öl mischen."),
                RecipeStep(text: "Auf einem Blech 35 Minuten backen.", timerSeconds: 2100),
            ]
        ),
    ]
}
