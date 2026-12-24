import Core
import Testing
@testable import CookMode

private func text(_ amount: Double?, _ unit: IngredientUnit?, from: Int = 2, to: Int = 2) -> String? {
    IngredientAmount.text(for: Ingredient(name: "Test", amount: amount, unit: unit), from: from, to: to)
}

@Test func scalesToServings() {
    #expect(text(800, .gram, from: 4, to: 2) == "400 g")
    #expect(text(800, .gram, from: 4, to: 6) == "1,2 kg")
    #expect(text(0.4, .liter) == "400 ml")
    #expect(text(1, .teaspoon, from: 2, to: 3) == "1½ TL")
    #expect(text(1, .piece, from: 4, to: 1) == "¼ Stk.")
    #expect(text(1, .pinch, from: 2, to: 4) == "2 Prisen")
}

@Test func handlesMissingAndInvalidValues() {
    #expect(text(nil, .gram) == nil)
    #expect(text(0, .gram) == nil)
    #expect(text(2, nil) == "2")
    #expect(text(100, .gram, from: 0, to: 4) == "100 g")
}
