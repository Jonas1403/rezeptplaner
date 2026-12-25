import Core
import Foundation

/// Zwischenergebnis der Extraktion. Fehlende Angaben bleiben `nil`, statt geraten zu werden.
struct ExtractedRecipe: Sendable, Equatable {
    var title: String?
    var servings: Int?
    var ingredients: [Ingredient] = []
    var steps: [RecipeStep] = []

    var isPlausible: Bool {
        ingredients.count >= 2 || (!ingredients.isEmpty && !steps.isEmpty) || steps.count >= 2
    }

    var amountCount: Int { ingredients.count { $0.amount != nil } }
}

/// Entwurf plus Hinweise, was in der Vorschau geprüft werden sollte.
struct ImportResult: Sendable, Equatable {
    var draft: RecipeDraft
    var hints: [ImportHint]

    init(_ recipe: ExtractedRecipe, sourceURL: URL?, imageData: Data? = nil) {
        draft = RecipeDraft(
            title: recipe.title ?? "Neues Rezept",
            ingredients: recipe.ingredients,
            steps: recipe.steps,
            sourceURL: sourceURL,
            imageData: imageData
        )
        hints = []
        if recipe.title == nil { hints.append(.missingTitle) }
        if let servings = recipe.servings { draft.servings = servings } else { hints.append(.missingServings) }
        if recipe.ingredients.isEmpty { hints.append(.missingIngredients) }
        if recipe.steps.isEmpty { hints.append(.missingSteps) }
    }
}

enum ImportHint: Sendable, Equatable, CaseIterable {
    case missingTitle, missingServings, missingIngredients, missingSteps

    var message: String {
        switch self {
        case .missingTitle: "Es wurde kein Titel gefunden."
        case .missingServings: "Es wurde keine Portionszahl gefunden. Bitte prüfe sie."
        case .missingIngredients: "Es wurden keine Zutaten gefunden."
        case .missingSteps: "Es wurde keine Zubereitung gefunden."
        }
    }
}
