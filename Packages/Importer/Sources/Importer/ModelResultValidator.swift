import Core
import Foundation

/// Rohausgabe des Sprachmodells, Zutaten als Zeilen aus dem Original.
struct ModelRecipe: Sendable, Equatable {
    var title: String
    var servings: Int?
    var ingredients: [String]
    var steps: [String]
}

/// Prüft die Modellausgabe gegen den Ausgangstext, damit keine erfundenen Mengen ins Rezept gelangen.
enum ModelResultValidator {
    /// `nil`, wenn die Zubereitung nicht durch den Text gedeckt ist. Dann gilt das regelbasierte Ergebnis.
    static func validate(_ model: ModelRecipe, against source: String) -> ExtractedRecipe? {
        let lines = source.split(whereSeparator: \.isNewline).map { line in
            (text: SearchText(String(line)), numbers: NumberScanner.allNumbers(in: String(line)))
        }
        let sourceText = SearchText(source)
        let sourceNumbers = NumberScanner.allNumbers(in: source)

        let ingredients = model.ingredients.compactMap { raw -> Ingredient? in
            guard var ingredient = IngredientLineParser.parse(raw) else { return nil }
            let words = words(in: ingredient.name)
            guard words.contains(where: sourceText.contains) else { return nil }
            // Die Menge muss in derselben Zeile stehen wie die Zutat.
            let numbers = NumberScanner.allNumbers(in: raw)
            let isGrounded = lines.contains { line in
                numbers.isSubset(of: line.numbers) && words.contains(where: line.text.contains)
            }
            if !isGrounded {
                ingredient.amount = nil
                ingredient.unit = nil
            }
            return ingredient
        }

        for step in model.steps {
            guard NumberScanner.allNumbers(in: removeNumbering(step)).isSubset(of: sourceNumbers) else { return nil }
            let words = words(in: step)
            guard words.count(where: sourceText.contains) * 2 >= words.count else { return nil }
        }

        let title = TextCleaner.cleanLine(model.title)
        return ExtractedRecipe(
            title: title.isEmpty ? nil : title,
            servings: model.servings.flatMap { (1...100).contains($0) && sourceNumbers.contains(Double($0)) ? $0 : nil },
            ingredients: ingredients,
            steps: model.steps.compactMap(StepText.step)
        )
    }

    /// Kurze Wörter wie "Ei" müssen als ganzes Wort vorkommen, längere auch als Wortteil.
    private struct SearchText {
        private let text: String
        private let tokens: Set<String>

        init(_ source: String) {
            text = source.lowercased()
            tokens = Set(ModelResultValidator.words(in: source))
        }

        func contains(_ word: String) -> Bool {
            word.count < 4 ? tokens.contains(word) : text.contains(word)
        }
    }

    private static func words(in text: String) -> [String] {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).filter { $0.count >= 2 }.map(String.init)
    }

    private static func removeNumbering(_ step: String) -> String {
        StepText.step(step)?.text ?? step
    }
}
