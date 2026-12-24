import Core
import Foundation

/// Liest Rezepte nach schema.org/Recipe aus den JSON-LD-Blöcken einer Webseite.
enum JSONLDRecipeParser {
    struct Result: Sendable, Equatable {
        var recipe: ExtractedRecipe
        var imageURL: URL?
    }

    static func parse(html: String, baseURL: URL) -> Result? {
        let roots = scriptBlocks(in: html).compactMap(decode)
        var recipes: [[String: JSONValue]] = []
        var index: [String: JSONValue] = [:]
        for root in roots { collect(root, depth: 0, recipes: &recipes, index: &index) }

        // Seiten verlinken oft weitere Rezepte in Kurzform, das vollständigste ist das eigentliche.
        var best: Result?
        for object in recipes {
            let candidate = result(from: object, index: index, baseURL: baseURL)
            let size = candidate.recipe.ingredients.count + candidate.recipe.steps.count
            if size > (best.map { $0.recipe.ingredients.count + $0.recipe.steps.count } ?? 0) { best = candidate }
        }
        return best
    }

    // MARK: JSON finden

    private static func scriptBlocks(in html: String) -> [String] {
        var blocks: [String] = []
        var position = html.startIndex
        while let open = html.range(of: "<script", options: .caseInsensitive, range: position..<html.endIndex),
              let tagEnd = html.range(of: ">", range: open.upperBound..<html.endIndex),
              let close = html.range(of: "</script", options: .caseInsensitive, range: tagEnd.upperBound..<html.endIndex) {
            if html[open.upperBound..<tagEnd.lowerBound].lowercased().contains("ld+json") {
                blocks.append(String(html[tagEnd.upperBound..<close.lowerBound]))
            }
            position = close.upperBound
        }
        return blocks
    }

    private static func decode(_ block: String) -> JSONValue? {
        // Kommentar- und CDATA-Hüllen sowie rohe Umbrüche in Zeichenketten kommen in der Praxis vor.
        let block = block.replacingOccurrences(of: "<![CDATA[", with: "").replacingOccurrences(of: "]]>", with: "")
        guard let start = block.firstIndex(where: { $0 == "{" || $0 == "[" }),
              let end = block.lastIndex(where: { $0 == "}" || $0 == "]" }), start < end else { return nil }
        let json = String(block[start...end])
        if let value = try? JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)) { return value }
        let cleaned = String(String.UnicodeScalarView(json.unicodeScalars.map { $0.value < 0x20 ? " " : $0 }))
        return try? JSONDecoder().decode(JSONValue.self, from: Data(cleaned.utf8))
    }

    private static func collect(
        _ value: JSONValue, depth: Int, recipes: inout [[String: JSONValue]], index: inout [String: JSONValue]
    ) {
        guard depth < 12 else { return }
        switch value {
        case .array(let values):
            for value in values { collect(value, depth: depth + 1, recipes: &recipes, index: &index) }
        case .object(let object):
            if let id = object["@id"]?.string, object.count > 1 { index[id] = value }
            if types(of: object).contains("recipe") { recipes.append(object) }
            for key in object.keys.sorted() {
                if let child = object[key] { collect(child, depth: depth + 1, recipes: &recipes, index: &index) }
            }
        default: break
        }
    }

    private static func types(of object: [String: JSONValue]) -> [String] {
        (object["@type"]?.list ?? []).compactMap { $0.string?.split(separator: "/").last?.lowercased() }
    }

    // MARK: Felder

    private static func result(from object: [String: JSONValue], index: [String: JSONValue], baseURL: URL) -> Result {
        let ingredients = (object["recipeIngredient"] ?? object["ingredients"])?.list ?? []
        let title = object["name"]?.text ?? object["headline"]?.text
        return Result(
            recipe: ExtractedRecipe(
                title: title?.replacingOccurrences(of: "\n", with: " "),
                servings: servings(from: object["recipeYield"] ?? object["yield"]),
                ingredients: ingredients.compactMap(\.text)
                    .flatMap { $0.split(separator: "\n") }
                    .compactMap { IngredientLineParser.parse(String($0)) },
                steps: object["recipeInstructions"].map { steps(from: $0, depth: 0) } ?? []
            ),
            imageURL: object["image"].flatMap { imageURL(from: $0, index: index, baseURL: baseURL) }
        )
    }

    static func servings(from value: JSONValue?) -> Int? {
        switch value {
        case .number(let number):
            return (1...100).contains(number) ? Int(number) : nil
        case .string(let text):
            return ServingsParser.servings(in: text) ?? ServingsParser.firstNumber(in: text)
        case .array(let values):
            // ["4", "4 Portionen"]: die ausführliche Angabe ist die verlässlichere.
            return values.lazy.compactMap { $0.string.flatMap(ServingsParser.servings) }.first
                ?? values.lazy.compactMap { servings(from: $0) }.first
        case .object(let object):
            return servings(from: object["value"] ?? object["minValue"])
        default:
            return nil
        }
    }

    private static func steps(from value: JSONValue, depth: Int) -> [RecipeStep] {
        guard depth < 6 else { return [] }
        switch value {
        case .string:
            return StepText.steps(fromLines: (value.text ?? "").split(separator: "\n").map(String.init))
        case .array(let values):
            return values.flatMap { steps(from: $0, depth: depth + 1) }
        case .object(let object):
            let isSection = types(of: object).contains("howtosection")
            if let children = object["itemListElement"], isSection || object["text"] == nil {
                var result = steps(from: children, depth: depth + 1)
                // Abschnitte kennt das Modell nicht, der Name steht deshalb vor dem ersten Schritt.
                if isSection, let name = object["name"]?.text, !result.isEmpty,
                   !["zubereitung", "anleitung", "schritte"].contains(name.lowercased()) {
                    result[0].text = "\(name.trimmingCharacters(in: CharacterSet(charactersIn: ": "))): \(result[0].text)"
                }
                return result
            }
            if let item = object["item"], object["text"] == nil { return steps(from: item, depth: depth + 1) }
            guard let text = (object["text"] ?? object["description"] ?? object["name"])?.text else { return [] }
            let step = StepText.step(text.replacingOccurrences(of: "\n", with: " "))
            guard var step else { return [] }
            if let duration = (object["performTime"] ?? object["totalTime"])?.string.flatMap(StepTimer.seconds(iso8601:)) {
                step.timerSeconds = duration
            }
            return [step]
        default:
            return []
        }
    }

    private static func imageURL(from value: JSONValue, index: [String: JSONValue], baseURL: URL, depth: Int = 0) -> URL? {
        guard depth < 4 else { return nil }
        switch value {
        case .string(let text):
            let address = HTMLText.decodeEntities(text.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !address.isEmpty, let url = URL(string: address, relativeTo: baseURL)?.absoluteURL else { return nil }
            return ["http", "https"].contains(url.scheme?.lowercased() ?? "") ? url : nil
        case .array(let values):
            return values.lazy.compactMap { imageURL(from: $0, index: index, baseURL: baseURL, depth: depth + 1) }.first
        case .object(let object):
            if let nested = object["url"] ?? object["contentUrl"] {
                return imageURL(from: nested, index: index, baseURL: baseURL, depth: depth + 1)
            }
            guard let id = object["@id"]?.string, let target = index[id] else { return nil }
            return imageURL(from: target, index: index, baseURL: baseURL, depth: depth + 1)
        default:
            return nil
        }
    }
}

enum JSONValue: Decodable, Sendable, Equatable {
    case string(String), number(Double), bool(Bool), array([JSONValue]), object([String: JSONValue]), null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null
        } else if let value = try? container.decode(String.self) { self = .string(value)
        } else if let value = try? container.decode(Bool.self) { self = .bool(value)
        } else if let value = try? container.decode(Double.self) { self = .number(value)
        } else if let value = try? container.decode([JSONValue].self) { self = .array(value)
        } else { self = .object(try container.decode([String: JSONValue].self)) }
    }

    var string: String? {
        if case .string(let value) = self { value } else { nil }
    }

    /// Text ohne HTML, `nil` wenn leer.
    var text: String? {
        switch self {
        case .string(let value):
            let plain = HTMLText.plain(value)
            return plain.isEmpty ? nil : plain
        case .array(let values): return values.lazy.compactMap(\.text).first
        case .object(let object): return object["@value"]?.text
        default: return nil
        }
    }

    /// Einzelwerte werden wie einelementige Listen behandelt.
    var list: [JSONValue] {
        if case .array(let values) = self { values } else { [self] }
    }
}
