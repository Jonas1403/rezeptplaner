import Core
import Foundation

enum RecipeSearch {
    /// Jedes Suchwort muss im Titel oder in einer Zutat vorkommen. Eine leere Suche trifft alles.
    static func matches(_ query: String, title: String, ingredientNames: [String]) -> Bool {
        let words = normalize(query).split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let fields = ([title] + ingredientNames).map(normalize)
        return words.allSatisfy { word in
            fields.contains { $0.contains(word) }
        }
    }

    static func filter(_ recipes: [Recipe], query: String) -> [Recipe] {
        recipes.filter {
            matches(query, title: $0.title, ingredientNames: $0.ingredients.map(\.name))
        }
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
