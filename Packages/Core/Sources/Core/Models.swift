import Foundation
import SwiftData

public enum IngredientUnit: String, Codable, Sendable, CaseIterable {
    case piece, gram, kilogram, milliliter, liter, teaspoon, tablespoon, pinch

    public var symbol: String {
        switch self {
        case .piece: "Stk."
        case .gram: "g"
        case .kilogram: "kg"
        case .milliliter: "ml"
        case .liter: "l"
        case .teaspoon: "TL"
        case .tablespoon: "EL"
        case .pinch: "Prise"
        }
    }
}

public struct Ingredient: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var amount: Double?
    public var unit: IngredientUnit?

    public init(id: UUID = UUID(), name: String, amount: Double? = nil, unit: IngredientUnit? = nil) {
        self.id = id
        self.name = name
        self.amount = amount
        self.unit = unit
    }
}

public struct ThermoStep: Codable, Sendable, Hashable {
    public var temperatureCelsius: Int?
    public var speed: Double?
    public var seconds: Int
    public var reverse: Bool
    public var attachment: String?

    public init(temperatureCelsius: Int? = nil, speed: Double? = nil, seconds: Int, reverse: Bool = false, attachment: String? = nil) {
        self.temperatureCelsius = temperatureCelsius
        self.speed = speed
        self.seconds = seconds
        self.reverse = reverse
        self.attachment = attachment
    }
}

public struct RecipeStep: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var text: String
    public var timerSeconds: Int?
    public var thermo: ThermoStep?

    public init(id: UUID = UUID(), text: String, timerSeconds: Int? = nil, thermo: ThermoStep? = nil) {
        self.id = id
        self.text = text
        self.timerSeconds = timerSeconds
        self.thermo = thermo
    }
}

public struct RecipeDraft: Sendable, Hashable {
    public var title: String
    public var servings: Int
    public var ingredients: [Ingredient]
    public var steps: [RecipeStep]
    public var sourceURL: URL?
    public var imageData: Data?

    public init(
        title: String,
        servings: Int = 2,
        ingredients: [Ingredient] = [],
        steps: [RecipeStep] = [],
        sourceURL: URL? = nil,
        imageData: Data? = nil
    ) {
        self.title = title
        self.servings = servings
        self.ingredients = ingredients
        self.steps = steps
        self.sourceURL = sourceURL
        self.imageData = imageData
    }
}

@Model
public final class Recipe {
    public var title: String
    public var servings: Int
    public var ingredients: [Ingredient]
    public var steps: [RecipeStep]
    public var sourceURL: URL?
    @Attribute(.externalStorage) public var imageData: Data?
    public var createdAt: Date
    /// Wird ein Rezept gelöscht, verschwinden auch seine Einträge im Wochenplan.
    @Relationship(deleteRule: .cascade, inverse: \PlannedMeal.recipe) public var plannedMeals: [PlannedMeal] = []

    public init(draft: RecipeDraft, createdAt: Date = .now) {
        self.title = draft.title
        self.servings = draft.servings
        self.ingredients = draft.ingredients
        self.steps = draft.steps
        self.sourceURL = draft.sourceURL
        self.imageData = draft.imageData
        self.createdAt = createdAt
    }
}

@Model
public final class PlannedMeal {
    public var day: Date
    public var servings: Int
    public var recipe: Recipe?

    public init(day: Date, servings: Int, recipe: Recipe) {
        self.day = day
        self.servings = servings
        self.recipe = recipe
    }
}

/// Abgehakte Position der aus dem Wochenplan berechneten Einkaufsliste.
@Model
public final class ShoppingCheck {
    /// Stabiler Schlüssel der zusammengeführten Zutat, vergeben vom Planner.
    public var itemKey: String
    public var weekStart: Date
    /// Menge beim Abhaken. Steigt der Bedarf danach, gilt die Position wieder als offen.
    public var amount: Double?

    public init(itemKey: String, weekStart: Date, amount: Double? = nil) {
        self.itemKey = itemKey
        self.weekStart = weekStart
        self.amount = amount
    }
}

/// Von Hand ergänzte Position der Einkaufsliste.
@Model
public final class ManualShoppingItem {
    public var name: String
    public var isChecked: Bool
    public var createdAt: Date

    public init(name: String, isChecked: Bool = false, createdAt: Date = .now) {
        self.name = name
        self.isChecked = isChecked
        self.createdAt = createdAt
    }
}
