import Core
import Foundation

enum GermanNumber {
    /// Liest "1,5", "1.500", "½", "1½" und "1 1/2". Ein einzelner Punkt wie in "1.5" gilt als Dezimaltrennzeichen.
    static func parse(_ text: String) -> Double? {
        var expanded = text
        for (symbol, fraction) in fractions {
            expanded = expanded.replacingOccurrences(of: symbol, with: " " + fraction)
        }
        let parts = expanded.split(whereSeparator: \.isWhitespace).map(String.init)
        switch parts.count {
        case 1:
            return parts[0].contains("/") ? fraction(parts[0]) : decimal(parts[0])
        case 2:
            guard isDigits(parts[0]), let whole = Double(parts[0]), let rest = fraction(parts[1]) else { return nil }
            return whole + rest
        default:
            return nil
        }
    }

    static func text(_ value: Double) -> String {
        value.formatted(
            .number.precision(.fractionLength(0...3)).grouping(.never).locale(QuantityFormatter.german)
        )
    }

    private static let fractions = [
        ("½", "1/2"), ("¼", "1/4"), ("¾", "3/4"), ("⅓", "1/3"), ("⅔", "2/3"), ("⅛", "1/8"),
    ]

    private static func fraction(_ text: String) -> Double? {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, parts.allSatisfy(isDigits),
              let numerator = Double(parts[0]), let denominator = Double(parts[1]), denominator > 0
        else { return nil }
        return numerator / denominator
    }

    private static func decimal(_ text: String) -> Double? {
        var number = text
        if number.contains(",") {
            number = number.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else {
            let groups = number.split(separator: ".", omittingEmptySubsequences: false)
            let isGrouped = groups.count > 1 && groups[0] != "0" && (1...3).contains(groups[0].count)
                && groups.dropFirst().allSatisfy { $0.count == 3 }
            if isGrouped { number = groups.joined() }
        }
        guard number.contains(where: { $0 != "." }),
              number.allSatisfy({ $0 == "." || ("0"..."9").contains($0) })
        else { return nil }
        return Double(number).flatMap { $0.isFinite ? $0 : nil }
    }

    private static func isDigits(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { ("0"..."9").contains($0) }
    }
}

/// Zahl in einem Textfeld. Ohne Änderung bleibt der genaue Ausgangswert erhalten, auch wenn der Text gerundet ist.
struct NumberField: Equatable {
    var text: String
    private let initialText: String
    private let initialValue: Double?

    init(_ value: Double? = nil) {
        initialValue = value
        initialText = value.map(GermanNumber.text) ?? ""
        text = initialText
    }

    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
    var isValid: Bool { isBlank || value != nil }
    var value: Double? { text == initialText ? initialValue : GermanNumber.parse(text) }
}

/// Arbeitskopie beim Bearbeiten. Das Rezept ändert sich erst mit `apply(to:)`.
struct RecipeEditDraft: Equatable {
    struct IngredientField: Equatable, Identifiable {
        let id: UUID
        var name: String
        var amount: NumberField
        var unit: IngredientUnit?

        init(_ ingredient: Ingredient = Ingredient(name: "")) {
            id = ingredient.id
            name = ingredient.name
            amount = NumberField(ingredient.usableAmount)
            unit = ingredient.unit
        }

        var isEmpty: Bool { name.trimmed.isEmpty && amount.isBlank }

        var problem: String? {
            if !amount.isValid { return "Die Menge ist keine gültige Zahl." }
            if !isEmpty, name.trimmed.isEmpty { return "Der Name der Zutat fehlt." }
            return nil
        }
    }

    struct StepField: Equatable, Identifiable {
        let id: UUID
        var text: String
        /// In Minuten, zum Beispiel "1,5".
        var timer: NumberField
        /// Hier nicht bearbeitbar, bleibt aber erhalten.
        let thermo: ThermoStep?

        init(_ step: RecipeStep = RecipeStep(text: "")) {
            id = step.id
            text = step.text
            timer = NumberField(step.timerSeconds.flatMap { $0 > 0 ? Double($0) / 60 : nil })
            thermo = step.thermo
        }

        var isEmpty: Bool { text.trimmed.isEmpty && timer.isBlank }

        var problem: String? {
            if !timer.isValid { return "Der Timer ist keine gültige Zahl." }
            if let minutes = timer.value, minutes > 24 * 60 { return "Der Timer darf höchstens 24 Stunden dauern." }
            if !isEmpty, text.trimmed.isEmpty { return "Der Text des Schritts fehlt." }
            return nil
        }

        var timerSeconds: Int? {
            guard problem == nil, let minutes = timer.value else { return nil }
            let seconds = Int((minutes * 60).rounded())
            return seconds > 0 ? seconds : nil
        }
    }

    var title: String
    var servings: Int
    var ingredients: [IngredientField]
    var steps: [StepField]

    init(title: String, servings: Int, ingredients: [Ingredient], steps: [RecipeStep]) {
        self.title = title
        self.servings = max(1, servings)
        self.ingredients = ingredients.map { IngredientField($0) }
        self.steps = steps.map { StepField($0) }
    }

    init(_ recipe: Recipe) {
        self.init(
            title: recipe.title,
            servings: recipe.servings,
            ingredients: recipe.ingredients,
            steps: recipe.steps
        )
    }

    var hasTitle: Bool { !title.trimmed.isEmpty }

    var canSave: Bool {
        hasTitle && ingredients.allSatisfy { $0.problem == nil } && steps.allSatisfy { $0.problem == nil }
    }

    var savedTitle: String { title.singleLine }

    /// Ohne leere Zeilen.
    var savedIngredients: [Ingredient] {
        ingredients.filter { !$0.isEmpty }.map { field in
            let amount = field.amount.value.flatMap { $0 > 0 ? $0 : nil }
            return Ingredient(id: field.id, name: field.name.singleLine, amount: amount, unit: field.unit)
        }
    }

    /// Ohne leere Zeilen.
    var savedSteps: [RecipeStep] {
        steps.filter { !$0.isEmpty }.map { field in
            RecipeStep(id: field.id, text: field.text.trimmed, timerSeconds: field.timerSeconds, thermo: field.thermo)
        }
    }

    func apply(to recipe: Recipe) {
        recipe.title = savedTitle
        recipe.servings = servings
        recipe.ingredients = savedIngredients
        recipe.steps = savedSteps
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Mehrzeilige Textfelder lassen Umbrüche zu, Titel und Zutaten sollen keine enthalten.
    var singleLine: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}
