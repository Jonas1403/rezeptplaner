import Core
import Foundation

/// Erkennt Rezepte in Freitext ohne Sprachmodell. Versteht Überschriften, kommt aber auch ohne sie aus.
enum RuleBasedExtractor {
    private enum Section { case intro, ingredients, steps, ignored }

    static func extract(from text: String) -> ExtractedRecipe {
        let lines = prepare(text)
        let headings = lines.map { heading($0, inSteps: false)?.section }
        let hasIngredientHeading = headings.contains(.ingredients)

        var recipe = ExtractedRecipe()
        var section = Section.intro
        var stepLines: [String] = []

        for (position, line) in lines.enumerated() {
            if section != .steps, recipe.servings == nil { recipe.servings = ServingsParser.servings(in: line) }

            if let heading = heading(line, inSteps: section == .steps) {
                section = heading.section
                guard !heading.content.isEmpty else { continue }
                if section == .ingredients {
                    recipe.ingredients += splitList(heading.content, always: true).compactMap(IngredientLineParser.parse)
                } else if section == .steps {
                    stepLines.append(heading.content)
                }
                continue
            }
            if isMetadata(line) { continue }

            // Ohne eigene Überschrift beginnt die Zubereitung mit der ersten Zeile, die wie ein Schritt klingt.
            let stepHeadingFollows = headings[position...].contains(.steps)
            let ingredientHeadingFollows = headings[position...].contains(.ingredients)

            switch section {
            case .intro:
                if !hasIngredientHeading, !looksLikeStep(line), looksLikeIngredient(line) {
                    section = .ingredients
                    recipe.ingredients += splitList(line).compactMap(IngredientLineParser.parse)
                } else if !hasIngredientHeading, !stepHeadingFollows, StepText.isNumbered(line) {
                    section = .steps
                    stepLines.append(line)
                } else if recipe.title == nil {
                    recipe.title = title(from: line)
                }
            case .ingredients:
                if !stepHeadingFollows, !ingredientHeadingFollows, looksLikeStep(line) {
                    section = .steps
                    stepLines.append(line)
                } else if wordCount(line) <= 12 {
                    appendIngredient(line, to: &recipe.ingredients)
                }
            case .steps:
                stepLines.append(line)
            case .ignored:
                break
            }
        }
        recipe.steps = StepText.steps(fromLines: stepLines)
        return recipe
    }

    // MARK: Vorbereitung

    private static func prepare(_ text: String) -> [String] {
        text
            .replacingOccurrences(of: "**", with: "")
            // Überschriften mitten im Fließtext bekommen eine eigene Zeile.
            .replacing(/[ \t]+(?=(?:Zutaten|Zubereitung|Anleitung)(?:\s+für\s+\d+\s+\p{L}+)?\s*:)/.ignoresCase(), with: "\n")
            .split(whereSeparator: \.isNewline)
            .map { line in
                let withoutTags = TextCleaner.removeEmoji(String(line))
                    .replacing(/(?:\s*[#@][\p{L}\p{N}_.]+)+\s*$/, with: "")
                    .replacingOccurrences(of: "#", with: "")
                return TextCleaner.cleanLine(withoutTags)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "~_=|[] "))
            }
            .filter { $0.contains(where: \.isLetter) && !isNoise($0) }
    }

    /// Bedienelemente aus Screenshots und typische Aufrufe in Beiträgen.
    private static func isNoise(_ line: String) -> Bool {
        let lower = line.lowercased()
        if line.wholeMatch(of: /[a-z0-9._]{3,30}/) != nil, line.contains(where: { "._0123456789".contains($0) }) { return true }
        if lower.wholeMatch(of: /(?:antworten|folgen|gefolgt|abonniert|kommentieren|kommentar hinzufügen.*|(?:\.\.\.|…)?\s*mehr(?: ansehen)?|weniger|original-?audio|teilen|speichern|gefällt .+|alle .*kommentare.*|vor \d+ \p{L}+|anzeige|werbung)/) != nil { return true }
        return lower.prefixMatch(of: /(?:folge? (?:mir|uns)|folgt (?:mir|uns)|speicher(?:e|t)? (?:dir|euch)|link in (?:der )?bio|rezept in (?:der )?bio|guten appetit|lasst es euch schmecken|lass es dir schmecken|viel spaß|schreib(?:t|e)? (?:mir|es)|markier(?:e|t)?\s)/) != nil
    }

    private static func isMetadata(_ line: String) -> Bool {
        line.prefixMatch(of: /(?:(?:vorbereitungs|zubereitungs|arbeits|gesamt|koch|back|ruhe|warte)zeit|dauer|schwierigkeit(?:sgrad)?|portionen|personen|kalorien|kcal|\d+\s*kcal|eiweiß\s*:|kohlenhydrate|fett\s*:|protein\s*:)(?!\p{L})/.ignoresCase()) != nil
            || line.wholeMatch(of: /(?:für\s+)?(?:ca\.?\s+)?(?:\d+|einer?|zwei|drei|vier|sechs)(?:\s*(?:-|–|bis)\s*\d+)?\s+(?:portion|person)(?:en)?\s*:?/.ignoresCase()) != nil
    }

    // MARK: Überschriften

    private static func heading(_ line: String, inSteps: Bool) -> (section: Section, content: String)? {
        let ingredients = /(?:die\s+|alle\s+)?(?:zutatenliste|zutaten|das brauchst du|das braucht ihr|du brauchst|ihr braucht|was du brauchst|ingredients)(?!\p{L})/
        let steps = /(?:und\s+)?(?:die\s+)?(?:zubereitungsschritte|zubereitung|anleitung|so geht['’´`]?s|so wird['’´`]?s gemacht|schritt für schritt|arbeitsschritte|schritte|instructions)(?!\p{L})/
        let ignored = /(?:nährwerte|nährwertangaben|makros)(?!\p{L})/

        let section: Section
        let end: String.Index
        if let match = line.prefixMatch(of: ingredients.ignoresCase()) { (section, end) = (.ingredients, match.range.upperBound)
        } else if let match = line.prefixMatch(of: steps.ignoresCase()) { (section, end) = (.steps, match.range.upperBound)
        } else if let match = line.prefixMatch(of: ignored.ignoresCase()) { (section, end) = (.ignored, match.range.upperBound)
        } else { return nil }

        let rest = line[end...].trimmingCharacters(in: .whitespaces)
        if rest.isEmpty || rest.allSatisfy({ "!:.-–—".contains($0) }) { return (section, "") }
        if rest.hasPrefix(":") { return (section, rest.dropFirst().trimmingCharacters(in: .whitespaces)) }

        // "Zutaten für 4 Personen:", "Zubereitung (30 Min.)". Sätze wie "Zutaten für den Teig verkneten." bleiben Schritte.
        guard rest.prefixMatch(of: /(?:für|pro|\(|-|–|\d)/.ignoresCase()) != nil else { return nil }
        if let colon = rest.firstIndex(of: ":") {
            guard wordCount(String(rest[..<colon])) <= 6 else { return nil }
            return (section, rest[rest.index(after: colon)...].trimmingCharacters(in: .whitespaces))
        }
        guard !inSteps || section == .steps, wordCount(rest) <= 5, !rest.hasSuffix("."), !containsVerb(rest) else { return nil }
        return (section, "")
    }

    // MARK: Zeilen einordnen

    private static func looksLikeIngredient(_ line: String) -> Bool {
        guard wordCount(line) <= 9, !StepText.isNumbered(line), let last = line.last, !"!?".contains(last) else { return false }
        return IngredientLineParser.parse(line)?.amount != nil
    }

    private static func looksLikeStep(_ line: String) -> Bool {
        if StepText.isNumbered(line) || containsVerb(line) { return true }
        return wordCount(line) >= 6 && (line.last.map { ".!".contains($0) } ?? false)
    }

    private static let verbs = [
        "schneiden", "hacken", "würfeln", "kochen", "köcheln", "backen", "braten", "dünsten", "rösten", "rühren", "mischen", "mengen",
        "geben", "heben", "legen", "gießen", "löschen", "würzen", "schmecken", "pürieren", "kneten", "lassen", "stellen", "servieren",
        "garnieren", "streuen", "reiben", "schälen", "waschen", "heizen", "erhitzen", "schmelzen", "teilen", "füllen", "formen", "ziehen",
        "kühlen", "ruhen", "fügen", "streichen", "wenden", "schlagen", "pressen", "mixen", "entfernen", "bringen", "rollen", "grillen",
        "garen", "tupfen", "träufeln", "decken",
    ]

    /// Kleingeschriebene Kochverben. "Öl zum braten" zählt nicht.
    private static func containsVerb(_ line: String) -> Bool {
        let words = line.split(whereSeparator: { !$0.isLetter })
        return words.indices.contains { index in
            guard words[index].first?.isLowercase == true, index == 0 || !["zum", "zur"].contains(words[index - 1].lowercased()) else { return false }
            return verbs.contains { words[index].hasSuffix($0) }
        }
    }

    private static func appendIngredient(_ line: String, to ingredients: inout [Ingredient]) {
        if line.hasPrefix("("), let last = ingredients.last {
            ingredients[ingredients.count - 1].name = "\(last.name) \(line)"
            return
        }
        ingredients += splitList(line).compactMap(IngredientLineParser.parse)
    }

    /// Trennt "200 g Mehl, 2 Eier", aber nicht "1 Zwiebel, gewürfelt" und nicht "0,5 l".
    private static func splitList(_ line: String, always: Bool = false) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        let characters = Array(line)
        for (index, character) in characters.enumerated() {
            if character == "(" { depth += 1 }
            if character == ")" { depth = max(0, depth - 1) }
            let isDecimal = index > 0 && index + 1 < characters.count && characters[index - 1].isNumber && characters[index + 1].isNumber
            if depth == 0, "•|;".contains(character) || (character == "," && !isDecimal) {
                parts.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        parts.append(current)
        parts = parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let withAmount = parts.count { IngredientLineParser.parse($0)?.amount != nil }
        guard always || withAmount >= 2 else { return [line] }
        if always, let last = parts.last, last.hasSuffix(".") { parts[parts.count - 1] = String(last.dropLast()) }
        return parts
    }

    private static func title(from line: String) -> String? {
        var title = line.replacing(/^rezept\s*:\s*/.ignoresCase(), with: "")
        if title.prefixMatch(of: /für\s+(?:den|die|das)\s.*:$/.ignoresCase()) != nil { return nil }
        if title.count > 70, let end = title.firstIndex(where: { ".!?:".contains($0) }) { title = String(title[..<end]) }
        if title.count > 80 {
            let short = title.prefix(80)
            title = String(short[..<(short.lastIndex(of: " ") ?? short.endIndex)]) + "…"
        }
        title = title.trimmingCharacters(in: CharacterSet(charactersIn: " :!.,-–|"))
        return title.contains(where: \.isLetter) ? title : nil
    }

    private static func wordCount(_ text: String) -> Int { text.split(separator: " ").count }
}
