import Core
import Foundation

/// Zerlegt deutsche Zutatenzeilen in Menge, Einheit und Name.
///
/// Bei Bereichen ("2-3 Zwiebeln") zählt der obere Wert, damit der Einkauf reicht. Einheiten, die `IngredientUnit`
/// nicht kennt (Dose, Bund, Zehe), bleiben im Namen, die Menge steht dann ohne Einheit.
enum IngredientLineParser {
    private static let units: [String: (unit: IngredientUnit, factor: Double)] = {
        var table: [String: (unit: IngredientUnit, factor: Double)] = [:]
        func add(_ unit: IngredientUnit, _ factor: Double = 1, _ names: String...) {
            for name in names { table[name] = (unit, factor) }
        }
        add(.gram, 1, "g", "gr", "gramm")
        add(.gram, 500, "pfund")
        add(.kilogram, 1, "kg", "kilo", "kilogramm")
        add(.milliliter, 1, "ml", "milliliter")
        add(.milliliter, 10, "cl", "zentiliter")
        add(.milliliter, 100, "dl", "deziliter")
        add(.liter, 1, "l", "ltr", "liter")
        add(.teaspoon, 1, "tl", "teel", "teelöffel", "teelöffeln")
        add(.tablespoon, 1, "el", "essl", "eßl", "esslöffel", "eßlöffel", "esslöffeln")
        add(.pinch, 1, "prise", "prisen", "pr")
        add(.piece, 1, "stk", "stck", "st", "stück", "stücke", "stücken")
        return table
    }()

    private static let otherUnits: Set<String> = [
        "dose", "dosen", "bund", "bd", "zehe", "zehen", "packung", "packungen", "pck", "pkg", "pack",
        "päckchen", "pkt", "paket", "glas", "gläser", "becher", "tasse", "tassen", "scheibe", "scheiben", "handvoll", "blatt", "blätter",
        "zweig", "zweige", "stange", "stangen", "kopf", "köpfe", "würfel", "kugel", "kugeln", "tüte", "tüten", "flasche", "flaschen",
        "rolle", "rollen", "msp", "messerspitze", "messerspitzen", "schuss", "spritzer", "tropfen", "cup", "cups", "stängel", "stengel",
        "stiel", "stiele", "knolle", "knollen", "beutel", "cm", "mm", "mg", "netz", "schale", "schalen", "riegel", "tafel", "tafeln",
        "portion", "portionen", "streifen", "ring", "ringe",
    ]

    /// `nil` bei leeren Zeilen und Zwischenüberschriften wie "Für den Teig:".
    static func parse(_ raw: String) -> Ingredient? {
        let line = TextCleaner.cleanLine(raw)
        guard line.contains(where: \.isLetter), !line.hasSuffix(":") else { return nil }
        return parseLeadingAmount(line) ?? parseTrailingAmount(line) ?? Ingredient(name: line)
    }

    private struct Quantity {
        var amount: Double
        var unit: IngredientUnit?
        var hasExplicitUnit: Bool
        var rest: String
    }

    private static func parseLeadingAmount(_ line: String) -> Ingredient? {
        guard let quantity = quantity(in: dropApproximation(line[...])) else { return nil }
        let name = tidyName(quantity.rest)
        guard name.contains(where: \.isLetter) else { return nil }
        return Ingredient(name: name, amount: quantity.amount, unit: quantity.unit)
    }

    /// "Mehl 200 g", "Mehl (200 g)", "Eier: 3"
    private static func parseTrailingAmount(_ line: String) -> Ingredient? {
        guard let start = line.firstIndex(where: NumberScanner.startsNumber), start > line.startIndex else { return nil }
        var name = line[..<start]
        guard name.contains(where: \.isLetter), let before = name.last, " :(-–".contains(before),
              let quantity = quantity(in: line[start...]),
              quantity.rest.allSatisfy({ ").,; ".contains($0) }) else { return nil }
        for word in ["ca.", "ca", "etwa", "circa", "~"] {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            if trimmed.lowercased().hasSuffix(" \(word)") { name = trimmed.dropLast(word.count) }
        }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard quantity.hasExplicitUnit || trimmed.hasSuffix(":") else { return nil }
        let result = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: " :(-–,"))
        guard !result.isEmpty else { return nil }
        return Ingredient(name: result, amount: quantity.amount, unit: quantity.unit)
    }

    private static func quantity(in text: Substring) -> Quantity? {
        guard var (amount, rest) = NumberScanner.scan(text) ?? NumberScanner.scanWord(text) else { return nil }

        if let separator = rest.prefixMatch(of: /\s*(?:-|–|—|bis)\s*/.ignoresCase()),
           let (upper, end) = NumberScanner.scan(rest[separator.range.upperBound...]) {
            amount = max(amount, upper)
            rest = end
        }
        if let times = rest.prefixMatch(of: /\s*[x×](?=[\s\d])\s*/.ignoresCase()) {
            rest = rest[times.range.upperBound...]
            if let (perItem, end) = NumberScanner.scan(rest) {
                amount *= perItem
                rest = end
            }
            rest = " " + rest
        }

        guard let next = rest.first else { return Quantity(amount: amount, unit: .piece, hasExplicitUnit: false, rest: "") }
        let hasSpace = next.isWhitespace
        rest = rest.drop(while: \.isWhitespace)
        // "20 % Fett", "7-Kräuter-Mischung" und "1. Schritt" beginnen nicht mit einer Menge.
        if let first = rest.first, "%°-–.:/".contains(first) { return nil }

        // "2 (400 g) Dosen Tomaten"
        var note = ""
        if let match = rest.prefixMatch(of: /(\([^)]*\))\s+/) {
            note = " \(match.output.1)"
            rest = rest[match.range.upperBound...]
        }

        var candidate = rest
        if let modifier = rest.prefixMatch(of: /(?:leicht\s+)?(?:gestrichene?r?|gehäufte?r?|gestr\.?|geh\.)\s*/.ignoresCase()) {
            candidate = rest[modifier.range.upperBound...]
        }
        let word = candidate.prefix(while: \.isLetter)
        // "2 L-Eier" meint die Größe, nicht Liter.
        if let match = units[word.lowercased()], candidate[word.endIndex...].first != "-" {
            var remainder = candidate[word.endIndex...]
            if remainder.first == "." { remainder = remainder.dropFirst() }
            return Quantity(amount: amount * match.factor, unit: match.unit, hasExplicitUnit: true, rest: remainder + note)
        }
        // "405er Mehl"
        if !hasSpace, rest.first?.isLowercase == true { return nil }
        let first = rest.prefix(while: \.isLetter).lowercased()
        let isOtherUnit = otherUnits.contains(first)
        return Quantity(amount: amount, unit: isOtherUnit ? nil : .piece, hasExplicitUnit: false, rest: rest + note)
    }

    private static func dropApproximation(_ text: Substring) -> Substring {
        guard let match = text.prefixMatch(of: /(?:(?:ca\.?|circa|etwa|ungefähr|rund|gut|knapp)\s+|ca\.|~\s*)/.ignoresCase()) else { return text }
        return text[match.range.upperBound...]
    }

    private static func tidyName(_ text: String) -> String {
        let name = text.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:"))
        // "250 g (1 Becher) Sahne" wird zu "Sahne (1 Becher)"
        if let match = name.wholeMatch(of: /(\([^)]*\))\s*(.+)/) { return "\(match.output.2) \(match.output.1)" }
        // "100 g/1 Tasse Reis" wird zu "Reis (1 Tasse)"
        if let match = name.wholeMatch(of: /\/\s*([\d.,½¼¾]+\s*\p{L}+\.?)\s+(.+)/) { return "\(match.output.2) (\(match.output.1))" }
        return name
    }
}
