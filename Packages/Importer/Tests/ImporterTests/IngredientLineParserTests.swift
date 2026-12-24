import Core
import Testing
@testable import Importer

@Suite struct IngredientLineParserTests {
    @Test(arguments: [
        ("200 g Mehl", 200, IngredientUnit.gram, "Mehl"),
        ("200g Mehl", 200, .gram, "Mehl"),
        ("- 250 gr. Butter", 250, .gram, "Butter"),
        ("1,5 kg Kartoffeln", 1.5, .kilogram, "Kartoffeln"),
        ("1.000 g Tomaten", 1000, .gram, "Tomaten"),
        ("1.5 kg Kürbis", 1.5, .kilogram, "Kürbis"),
        ("½ TL Salz", 0.5, .teaspoon, "Salz"),
        ("1/2 Teelöffel Zimt", 0.5, .teaspoon, "Zimt"),
        ("1 1/2 EL Öl", 1.5, .tablespoon, "Öl"),
        ("1½ Esslöffel Honig", 1.5, .tablespoon, "Honig"),
        ("2 gestr. TL Backpulver", 2, .teaspoon, "Backpulver"),
        ("2 gehäufte EL Kakao", 2, .tablespoon, "Kakao"),
        ("500 ml Milch", 500, .milliliter, "Milch"),
        ("2 cl Rum", 20, .milliliter, "Rum"),
        ("1 dl Sahne", 100, .milliliter, "Sahne"),
        ("0,75 Liter Brühe", 0.75, .liter, "Brühe"),
        ("1 L Wasser", 1, .liter, "Wasser"),
        ("1 Pfund Spargel", 500, .gram, "Spargel"),
        ("1 Prise Muskat", 1, .pinch, "Muskat"),
        ("Eine Prise Zucker", 1, .pinch, "Zucker"),
        ("2 Prisen Salz", 2, .pinch, "Salz"),
        ("3 Stück Birnen", 3, .piece, "Birnen"),
        ("2 Stk. Paprika", 2, .piece, "Paprika"),
        ("1 Zwiebel", 1, .piece, "Zwiebel"),
        ("3 Eier (Größe M)", 3, .piece, "Eier (Größe M)"),
        ("Zwei große Möhren", 2, .piece, "große Möhren"),
        ("Eine halbe Zitrone", 0.5, .piece, "Zitrone"),
        ("2-3 Kartoffeln", 3, .piece, "Kartoffeln"),
        ("1 – 2 EL Essig", 2, .tablespoon, "Essig"),
        ("1/2 bis 1 TL Chili", 1, .teaspoon, "Chili"),
        ("ca. 300 g Brokkoli", 300, .gram, "Brokkoli"),
        ("2 x 250 g Quark", 500, .gram, "Quark"),
        ("2x Lauch", 2, .piece, "Lauch"),
        ("250 g (1 Becher) Sahne", 250, .gram, "Sahne (1 Becher)"),
        ("🥕 300 g Karotten 🥕", 300, .gram, "Karotten"),
        ("Mehl 200 g", 200, .gram, "Mehl"),
        ("Hafer: ca. 80g", 80, .gram, "Hafer"),
        ("Butter (50 g)", 50, .gram, "Butter"),
        ("2 L-Eier", 2, .piece, "L-Eier"),
        ("100 g/1 Tasse Reis", 100, .gram, "Reis (1 Tasse)"),
        ("Eier: 3", 3, .piece, "Eier"),
    ])
    func readsAmountAndUnit(line: String, amount: Double, unit: IngredientUnit, name: String) throws {
        let ingredient = try #require(IngredientLineParser.parse(line))
        #expect(ingredient.name == name)
        #expect(ingredient.unit == unit)
        #expect(abs(try #require(ingredient.amount) - amount) < 0.001)
    }

    @Test(arguments: [
        ("2 Dosen Kichererbsen", 2.0, "Dosen Kichererbsen"),
        ("½ Bund Petersilie", 0.5, "Bund Petersilie"),
        ("3 Zehen Knoblauch", 3, "Zehen Knoblauch"),
        ("1 Pck. Vanillezucker", 1, "Pck. Vanillezucker"),
        ("2 (400 g) Dosen Tomaten", 2, "Dosen Tomaten (400 g)"),
        ("1 Dose (400 g) Mais", 1, "Dose (400 g) Mais"),
    ])
    func keepsOtherUnitsInName(line: String, amount: Double, name: String) throws {
        let ingredient = try #require(IngredientLineParser.parse(line))
        #expect(ingredient.name == name)
        #expect(ingredient.amount == amount)
        #expect(ingredient.unit == nil)
    }

    @Test(arguments: [
        "Salz und Pfeffer", "etwas Olivenöl", "Ein wenig Butter", "Mehl Type 405", "7-Kräuter-Mischung", "Petersilie zum Garnieren", "405er Mehl",
    ])
    func keepsLinesWithoutAmount(line: String) throws {
        let ingredient = try #require(IngredientLineParser.parse(line))
        #expect(ingredient.name == line)
        #expect(ingredient.amount == nil)
        #expect(ingredient.unit == nil)
    }

    @Test(arguments: ["", "   ", "•", "Für den Teig:"])
    func skipsEmptyLinesAndHeadings(line: String) {
        #expect(IngredientLineParser.parse(line) == nil)
    }
}
