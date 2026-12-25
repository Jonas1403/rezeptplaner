import Testing
@testable import Planner

@Suite struct RecipeSearchTests {
    @Test(arguments: [
        ("", true),
        ("   ", true),
        ("OFENGEMÜSE", true),
        ("ofengemuse", true),
        ("Süßkartoffel", true),
        ("suss", true),
        ("ofen feta", true),
        ("ofen reis", false),
        ("Suppe", false),
    ])
    func matches(query: String, expected: Bool) {
        let result = RecipeSearch.matches(
            query,
            title: "Ofengemüse",
            ingredientNames: ["Süßkartoffeln", "Feta"]
        )
        #expect(result == expected)
    }
}
