import Core
import Foundation

/// Bearbeitbare Fassung eines Entwurfs. Zahlen bleiben Text, bis gespeichert wird.
struct PreviewDraft: Equatable {
    /// Ohne Änderung bleibt der genaue Ausgangswert erhalten, auch wenn die Anzeige gerundet ist.
    struct NumberField: Equatable {
        var text: String
        private let initialText: String
        private let initialValue: Double?

        init(_ value: Double? = nil) {
            initialValue = value
            initialText = value?.formatted(
                .number.precision(.fractionLength(0...3)).grouping(.never).locale(Locale(identifier: "de_DE"))
            ) ?? ""
            text = initialText
        }

        var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
        var isValid: Bool { isBlank || value != nil }
        var value: Double? { text == initialText ? initialValue : NumberScanner.value(of: text) }
    }

    struct IngredientField: Equatable, Identifiable {
        let id: UUID
        var name: String
        var amount: NumberField
        var unit: IngredientUnit?

        init(_ ingredient: Ingredient = Ingredient(name: "")) {
            id = ingredient.id
            name = ingredient.name
            amount = NumberField(ingredient.amount)
            unit = ingredient.unit
        }

        var isEmpty: Bool { name.isBlank && amount.isBlank }

        var problem: String? {
            if !amount.isValid { return "Die Menge ist keine gültige Zahl." }
            return !isEmpty && name.isBlank ? "Der Name der Zutat fehlt." : nil
        }
    }

    struct StepField: Equatable, Identifiable {
        let id: UUID
        var text: String
        /// In Minuten, zum Beispiel "1,5".
        var timer: NumberField

        init(_ step: RecipeStep = RecipeStep(text: "")) {
            id = step.id
            text = step.text
            timer = NumberField(step.timerSeconds.map { Double($0) / 60 })
        }

        var isEmpty: Bool { text.isBlank && timer.isBlank }

        var problem: String? {
            if !timer.isValid { return "Der Timer ist keine gültige Zahl." }
            if let minutes = timer.value, minutes > 24 * 60 { return "Der Timer darf höchstens 24 Stunden dauern." }
            return !isEmpty && text.isBlank ? "Der Text des Schritts fehlt." : nil
        }
    }

    var title: String
    var servings: Int
    var ingredients: [IngredientField]
    var steps: [StepField]
    var imageData: Data?
    let sourceURL: URL?
    private let hints: [ImportHint]
    private let initialServings: Int

    /// Leeres Rezept zum Eintippen.
    init() {
        self.init(RecipeDraft(title: ""), hints: [])
        ingredients = [IngredientField()]
        steps = [StepField()]
    }

    init(_ result: ImportResult) {
        self.init(result.draft, hints: result.hints)
        // Der Platzhalter soll nicht versehentlich gespeichert werden.
        if hints.contains(.missingTitle) { title = "" }
    }

    private init(_ draft: RecipeDraft, hints: [ImportHint]) {
        title = draft.title
        servings = max(1, draft.servings)
        initialServings = servings
        ingredients = draft.ingredients.map { IngredientField($0) }
        steps = draft.steps.map { StepField($0) }
        imageData = draft.imageData
        sourceURL = draft.sourceURL
        self.hints = hints
    }

    /// Hinweise verschwinden, sobald die Lücke gefüllt ist.
    var activeHints: [ImportHint] {
        hints.filter { hint in
            switch hint {
            case .missingTitle: title.isBlank
            case .missingServings: servings == initialServings
            case .missingIngredients: ingredients.allSatisfy(\.isEmpty)
            case .missingSteps: steps.allSatisfy(\.isEmpty)
            }
        }
    }

    var canSave: Bool {
        !title.isBlank && ingredients.allSatisfy { $0.problem == nil } && steps.allSatisfy { $0.problem == nil }
    }

    /// Bereinigtes Ergebnis ohne leere Zeilen.
    var recipeDraft: RecipeDraft {
        RecipeDraft(
            title: TextCleaner.collapseSpaces(title),
            servings: servings,
            ingredients: ingredients.filter { !$0.isEmpty }.map { field in
                Ingredient(
                    id: field.id,
                    name: TextCleaner.collapseSpaces(field.name),
                    amount: field.amount.value.flatMap { $0 > 0 ? $0 : nil },
                    unit: field.unit
                )
            },
            steps: steps.filter { !$0.isEmpty }.map { field in
                let seconds = field.timer.value.map { Int(($0 * 60).rounded()) }
                return RecipeStep(
                    id: field.id,
                    text: field.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    timerSeconds: seconds.flatMap { $0 > 0 ? $0 : nil }
                )
            },
            sourceURL: sourceURL,
            imageData: imageData
        )
    }
}

private extension String {
    var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
