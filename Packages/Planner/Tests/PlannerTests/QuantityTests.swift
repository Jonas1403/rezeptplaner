import Core
import Foundation
import Testing
@testable import Planner

@Suite struct QuantityTests {
    @Test(arguments: [(2, 4, 2.0), (4, 2, 0.5), (3, 3, 1.0), (2, 0, 0.5), (0, 4, 1.0), (-1, 4, 1.0)])
    func factor(original: Int, target: Int, expected: Double) {
        #expect(ServingScaler.factor(from: original, to: target) == expected)
    }

    @Test func scalingKeepsIdentityAndUnit() {
        let flour = Ingredient(name: "Mehl", amount: 250, unit: .gram)
        let scaled = flour.scaled(by: 2)
        #expect(scaled.id == flour.id)
        #expect(scaled.unit == .gram)
        #expect(scaled.amount == 500)
    }

    @Test(arguments: [nil, 0, -2, Double.nan, Double.infinity] as [Double?])
    func missingOrInvalidAmountHasNoText(amount: Double?) {
        let scaled = Ingredient(name: "Salz", amount: amount).scaled(by: 3)
        #expect(scaled.amount == nil)
        #expect(scaled.quantityText == nil)
    }

    @Test(arguments: [
        (250, .gram, "250 g"),
        (133.333, .gram, "133 g"),
        (2.5, .gram, "2,5 g"),
        (0.25, .gram, "0,25 g"),
        (999.8, .gram, "1 kg"),
        (1500, .gram, "1,5 kg"),
        (1234, .gram, "1,23 kg"),
        (0.5, .kilogram, "500 g"),
        (2, .kilogram, "2 kg"),
        (750, .milliliter, "750 ml"),
        (1250, .milliliter, "1,25 l"),
        (0.4, .liter, "400 ml"),
    ] as [(Double, IngredientUnit, String)])
    func metric(amount: Double, unit: IngredientUnit, expected: String) {
        #expect(QuantityFormatter.string(amount: amount, unit: unit) == expected)
    }

    @Test(arguments: [
        (0.5, .piece, "½ Stk."),
        (1.5, .piece, "1½ Stk."),
        (3, .piece, "3 Stk."),
        (2.95, .piece, "3 Stk."),
        (0.25, .teaspoon, "¼ TL"),
        (1.0 / 3.0, .tablespoon, "⅓ EL"),
        (2.0 + 2.0 / 3.0, .tablespoon, "2⅔ EL"),
        (0.75, .tablespoon, "¾ EL"),
        (0.125, .teaspoon, "⅛ TL"),
        (0.05, .teaspoon, "0,05 TL"),
        (12.4, .piece, "12½ Stk."),
        (1, .pinch, "1 Prise"),
        (2, .pinch, "2 Prisen"),
        (1.5, nil, "1½"),
    ] as [(Double, IngredientUnit?, String)])
    func fractions(amount: Double, unit: IngredientUnit?, expected: String) {
        #expect(QuantityFormatter.string(amount: amount, unit: unit) == expected)
    }

    @Test func hugeAmountDoesNotCrash() {
        #expect(!QuantityFormatter.string(amount: 1e30, unit: .piece).isEmpty)
    }
}
