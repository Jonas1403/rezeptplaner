import Core
import Foundation

/// Bedarf eines geplanten Gerichts als reiner Wert.
struct MealRequirement: Sendable, Hashable {
    var recipeTitle: String
    var recipeServings: Int
    var plannedServings: Int
    var ingredients: [Ingredient]
}

extension MealRequirement {
    init?(_ meal: PlannedMeal) {
        guard let recipe = meal.recipe else { return nil }
        self.init(
            recipeTitle: recipe.title,
            recipeServings: recipe.servings,
            plannedServings: meal.servings,
            ingredients: recipe.ingredients
        )
    }
}

/// Nur innerhalb einer Dimension wird addiert. Der Rohwert ist Teil des gespeicherten `itemKey`.
enum QuantityDimension: String, Sendable {
    case mass, volume, count, pinch, unspecified
}

extension IngredientUnit {
    var dimension: QuantityDimension {
        switch self {
        case .gram, .kilogram: .mass
        case .milliliter, .liter, .teaspoon, .tablespoon: .volume
        case .piece: .count
        case .pinch: .pinch
        }
    }

    /// Faktor in die Basiseinheit der Dimension (g, ml, Stück, Prise).
    var baseFactor: Double {
        switch self {
        case .kilogram, .liter: 1000
        case .teaspoon: 5
        case .tablespoon: 15
        case .gram, .milliliter, .piece, .pinch: 1
        }
    }
}

struct ShoppingItem: Sendable, Hashable, Identifiable {
    /// Stabil gegenüber Schreibweise, Reihenfolge und Einheit innerhalb derselben Dimension.
    let itemKey: String
    let name: String
    /// Summe in der Basiseinheit (g, ml, Stück, Prise), `nil` ohne Menge.
    let amount: Double?
    let displayUnit: IngredientUnit?
    /// Titel der Herkunftsrezepte, ohne Doppelte, alphabetisch.
    let recipeTitles: [String]

    var id: String { itemKey }

    var quantityText: String? {
        amount.map {
            QuantityFormatter.string(amount: $0 / (displayUnit?.baseFactor ?? 1), unit: displayUnit)
        }
    }
}

enum ShoppingListBuilder {
    static func items(for meals: [MealRequirement]) -> [ShoppingItem] {
        var groups: [String: Group] = [:]

        for meal in meals {
            let factor = ServingScaler.factor(from: meal.recipeServings, to: meal.plannedServings)
            for ingredient in meal.ingredients {
                let nameKey = IngredientNameKey.make(ingredient.name)
                guard !nameKey.isEmpty else { continue }

                let amount = ingredient.scaled(by: factor).usableAmount
                // Eine Zahl ohne Einheit ("2 Zwiebeln") ist eine Stückzahl.
                let dimension: QuantityDimension = amount == nil ? .unspecified : (ingredient.unit?.dimension ?? .count)
                let key = nameKey + "|" + dimension.rawValue

                var group = groups[key] ?? Group(dimension: dimension)
                group.names.insert(displayName(ingredient.name))
                group.titles.insert(meal.recipeTitle)
                if let amount {
                    group.amount += amount * (ingredient.unit?.baseFactor ?? 1)
                    if let unit = ingredient.unit { group.units.insert(unit) }
                }
                groups[key] = group
            }
        }

        return groups
            .map { key, group in
                ShoppingItem(
                    itemKey: key,
                    name: group.preferredName,
                    amount: group.dimension == .unspecified ? nil : group.amount,
                    displayUnit: group.displayUnit,
                    recipeTitles: group.titles.sorted { isOrdered($0, $1) }
                )
            }
            .sorted { lhs, rhs in
                lhs.name == rhs.name ? lhs.itemKey < rhs.itemKey : isOrdered(lhs.name, rhs.name)
            }
    }

    private struct Group {
        let dimension: QuantityDimension
        var amount = 0.0
        var names: Set<String> = []
        var titles: Set<String> = []
        var units: Set<IngredientUnit> = []

        init(dimension: QuantityDimension) {
            self.dimension = dimension
        }

        /// Großgeschriebene und längere Formen zuerst, das ergibt "Zwiebeln" statt "zwiebel".
        var preferredName: String {
            names.min { lhs, rhs in
                let lhsUpper = lhs.first?.isUppercase ?? false
                let rhsUpper = rhs.first?.isUppercase ?? false
                if lhsUpper != rhsUpper { return lhsUpper }
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs < rhs
            } ?? ""
        }

        /// Reine Löffelmengen bleiben Löffel, sobald ml oder l dazukommen, wird in ml angezeigt.
        var displayUnit: IngredientUnit? {
            switch dimension {
            case .mass: .gram
            case .volume:
                if units == [.teaspoon] {
                    .teaspoon
                } else if units.isSubset(of: [.teaspoon, .tablespoon]) {
                    .tablespoon
                } else {
                    .milliliter
                }
            case .count: units.isEmpty ? nil : .piece
            case .pinch: .pinch
            case .unspecified: nil
            }
        }
    }

    private static func displayName(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func isOrdered(_ lhs: String, _ rhs: String) -> Bool {
        let result = lhs.compare(rhs, options: .caseInsensitive, range: nil, locale: QuantityFormatter.german)
        return result == .orderedSame ? lhs < rhs : result == .orderedAscending
    }
}
