import Foundation

enum ServingsParser {
    /// Portionen aus Angaben wie "für 4 Personen", "2-3 Portionen", "Portionen: 4" oder "ergibt 12 Stück".
    static func servings(in text: String) -> Int? {
        // "450 kcal pro 1 Portion" beschreibt keine Rezeptmenge.
        guard !text.lowercased().contains("kcal") else { return nil }
        if let match = text.firstMatch(
            of: /(?:^|[^\p{L}\d,.\/])(\d{1,3}|eine|einer|zwei|drei|vier|fünf|sechs|acht|zehn|zwölf)(?:\s*(?:-|–|bis|\/)\s*\d{1,3})?\s*(?:große\s+|kleine\s+)?(?:portion|person|pers\b|leute|esser)/
                .ignoresCase()
        ) { return value(match.output.1) }
        if let match = text.firstMatch(of: /(?:portionen|personen|servings)\s*:?\s*(\d{1,3})/.ignoresCase()) { return value(match.output.1) }
        if let match = text.firstMatch(of: /(?:ergibt|reicht\s+für|ausreichend\s+für)\s+(?:ca\.?\s+|etwa\s+)?(\d{1,3})(?!\s*(?:g|kg|ml|l)\b)/.ignoresCase()) {
            return value(match.output.1)
        }
        // "Für 12 Muffins", "Für 4"
        if let match = text.wholeMatch(of: /für\s+(?:ca\.?\s+)?(\d{1,3})(?:\s+\p{L}+)?(?:\s*\([^)]*\))?:?/.ignoresCase()) { return value(match.output.1) }
        return nil
    }

    static func firstNumber(in text: String) -> Int? {
        text.firstMatch(of: /\d+/).flatMap { value($0.output) }
    }

    private static func value(_ text: Substring) -> Int? {
        let number = NumberScanner.scan(text)?.value ?? NumberScanner.scanWord(text + " ")?.value
        guard let number, (1...100).contains(number) else { return nil }
        return Int(number)
    }
}
