import Core
import Foundation

enum ServingScaler {
    /// Ohne gültige Ausgangsportionen fehlt die Bezugsgröße, dann bleiben die Mengen unverändert.
    static func factor(from original: Int, to target: Int) -> Double {
        guard original > 0 else { return 1 }
        return Double(max(1, target)) / Double(original)
    }

    /// Auswahlbereich für Portionen, der auch einen ungewöhnlich großen Ausgangswert enthält.
    static func range(including servings: Int) -> ClosedRange<Int> {
        1...max(99, servings)
    }

    static func text(_ servings: Int) -> String {
        servings == 1 ? "1 Portion" : "\(servings) Portionen"
    }
}

extension Ingredient {
    /// Menge, mit der sich rechnen lässt. 0, negative und ungültige Werte zählen als "ohne Menge".
    var usableAmount: Double? {
        guard let amount, amount.isFinite, amount > 0 else { return nil }
        return amount
    }

    func scaled(by factor: Double) -> Ingredient {
        var copy = self
        copy.amount = usableAmount.map { $0 * factor }
        return copy
    }

    /// Zum Beispiel "1,5 kg" oder "½ TL", `nil` ohne Menge.
    var quantityText: String? {
        usableAmount.map { QuantityFormatter.string(amount: $0, unit: unit) }
    }
}

enum QuantityFormatter {
    static let german = Locale(identifier: "de_DE")

    static func string(amount: Double, unit: IngredientUnit?, locale: Locale = german) -> String {
        switch unit {
        case .gram:
            metric(amount, small: .gram, large: .kilogram, locale: locale)
        case .kilogram:
            metric(amount * 1000, small: .gram, large: .kilogram, locale: locale)
        case .milliliter:
            metric(amount, small: .milliliter, large: .liter, locale: locale)
        case .liter:
            metric(amount * 1000, small: .milliliter, large: .liter, locale: locale)
        case .pinch:
            fraction(amount, locale: locale) + (amount > 1.125 ? " Prisen" : " Prise")
        case .piece, .teaspoon, .tablespoon:
            fraction(amount, locale: locale) + " " + (unit?.symbol ?? "")
        case nil:
            fraction(amount, locale: locale)
        }
    }

    private static func metric(
        _ amount: Double,
        small: IngredientUnit,
        large: IngredientUnit,
        locale: Locale
    ) -> String {
        // Erst runden, dann die Einheit wählen: 999,8 g werden zu 1 kg.
        if amount.rounded() >= 1000 {
            return number(amount / 1000, maxDigits: 2, locale: locale) + " " + large.symbol
        }
        let digits = amount < 1 ? 2 : (amount < 10 ? 1 : 0)
        return number(max(amount, 0.01), maxDigits: digits, locale: locale) + " " + small.symbol
    }

    /// Rundet auf küchenübliche Brüche. Ab 10 genügen halbe Schritte.
    private static func fraction(_ amount: Double, locale: Locale) -> String {
        let whole = amount.rounded(.down)
        let rest = amount - whole

        var steps: [(value: Double, symbol: String)] = [(0, ""), (0.5, "½"), (1, "")]
        if whole < 10 {
            steps.append((0.25, "¼"))
            steps.append((1.0 / 3.0, "⅓"))
            steps.append((2.0 / 3.0, "⅔"))
            steps.append((0.75, "¾"))
        }
        if whole == 0 {
            steps.append((0.125, "⅛"))
        }
        guard let nearest = steps.min(by: { abs($0.value - rest) < abs($1.value - rest) }) else {
            return number(amount, maxDigits: 2, locale: locale)
        }

        if nearest.symbol.isEmpty {
            let rounded = whole + nearest.value
            return rounded == 0
                ? number(max(amount, 0.01), maxDigits: 2, locale: locale)
                : number(rounded, maxDigits: 0, locale: locale)
        }
        return whole == 0 ? nearest.symbol : number(whole, maxDigits: 0, locale: locale) + nearest.symbol
    }

    private static func number(_ value: Double, maxDigits: Int, locale: Locale) -> String {
        value.formatted(
            .number.precision(.fractionLength(0...maxDigits)).grouping(.never).locale(locale)
        )
    }
}
