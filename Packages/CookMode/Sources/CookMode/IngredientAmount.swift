import Core
import Foundation

/// Mengen für die Zutatenliste im Kochmodus. Schreibweise wie in der Rezeptansicht des Planners,
/// der hier nicht importiert werden darf.
enum IngredientAmount {
    private static let german = Locale(identifier: "de_DE")

    /// Zum Beispiel „1,2 kg“ oder „1½ TL“, `nil` ohne brauchbare Menge.
    static func text(for ingredient: Ingredient, from originalServings: Int, to servings: Int) -> String? {
        guard let amount = ingredient.amount, amount.isFinite, amount > 0 else { return nil }
        let factor = originalServings > 0 ? Double(max(1, servings)) / Double(originalServings) : 1
        let scaled = amount * factor
        switch ingredient.unit {
        case .gram: return metric(scaled, small: .gram, large: .kilogram)
        case .kilogram: return metric(scaled * 1000, small: .gram, large: .kilogram)
        case .milliliter: return metric(scaled, small: .milliliter, large: .liter)
        case .liter: return metric(scaled * 1000, small: .milliliter, large: .liter)
        case .pinch: return fraction(scaled) + (scaled > 1.125 ? " Prisen" : " Prise")
        case .piece, .teaspoon, .tablespoon: return fraction(scaled) + " " + (ingredient.unit?.symbol ?? "")
        case nil: return fraction(scaled)
        }
    }

    private static func metric(_ amount: Double, small: IngredientUnit, large: IngredientUnit) -> String {
        if amount.rounded() >= 1000 {
            return number(amount / 1000, digits: 2) + " " + large.symbol
        }
        return number(max(amount, 0.01), digits: amount < 1 ? 2 : (amount < 10 ? 1 : 0)) + " " + small.symbol
    }

    /// Rundet auf küchenübliche Brüche, ab 10 auf halbe.
    private static func fraction(_ amount: Double) -> String {
        let whole = amount.rounded(.down)
        var steps: [(value: Double, symbol: String)] = [(0, ""), (0.5, "½"), (1, "")]
        if whole < 10 {
            steps += [(0.25, "¼"), (1.0 / 3.0, "⅓"), (2.0 / 3.0, "⅔"), (0.75, "¾")]
        }
        if whole == 0 {
            steps.append((0.125, "⅛"))
        }
        let rest = amount - whole
        guard let nearest = steps.min(by: { abs($0.value - rest) < abs($1.value - rest) }) else { return "" }
        if nearest.symbol.isEmpty {
            let rounded = whole + nearest.value
            return rounded == 0 ? number(max(amount, 0.01), digits: 2) : number(rounded, digits: 0)
        }
        return whole == 0 ? nearest.symbol : number(whole, digits: 0) + nearest.symbol
    }

    private static func number(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(0...digits)).grouping(.never).locale(german))
    }
}
