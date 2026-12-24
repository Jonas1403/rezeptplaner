import Core
import Testing
@testable import Importer

@Suite struct RuleBasedExtractorTests {
    @Test func readsPostWithHeadings() {
        let recipe = RuleBasedExtractor.extract(from: """
            🍝 Cremige Zitronenpasta 🍋
            Mein liebstes Gericht nach einem langen Tag!
            .
            Zutaten für 2 Personen 👇
            ▪️ 250 g Spaghetti
            ▪️ 1 Bio-Zitrone
            ▪️ 150 ml Sahne
            ▪️ 2 Zehen Knoblauch
            ▪️ Salz & Pfeffer
            ⠀
            So geht’s:
            1️⃣ Spaghetti in Salzwasser 9 Minuten kochen.
            2️⃣ Knoblauch hacken und in der Sahne
            erwärmen.
            3️⃣ Alles mit Zitronensaft mischen.

            Folge mir für mehr Rezepte!
            #pasta #schnellerezepte #zitrone
            """)
        #expect(recipe.title == "Cremige Zitronenpasta")
        #expect(recipe.servings == 2)
        #expect(recipe.ingredients.map(\.name) == ["Spaghetti", "Bio-Zitrone", "Sahne", "Zehen Knoblauch", "Salz & Pfeffer"])
        #expect(recipe.ingredients.map(\.amount) == [250, 1, 150, 2, nil])
        #expect(recipe.steps.map(\.text) == [
            "Spaghetti in Salzwasser 9 Minuten kochen.",
            "Knoblauch hacken und in der Sahne erwärmen.",
            "Alles mit Zitronensaft mischen.",
        ])
        #expect(recipe.steps[0].timerSeconds == 540)
    }

    @Test func readsPostWithoutHeadings() {
        let recipe = RuleBasedExtractor.extract(from: """
            Schneller Bohnensalat 🥗
            1 Dose weiße Bohnen
            1 rote Zwiebel
            3 EL Olivenöl
            Salz und Pfeffer
            Bohnen abspülen und abtropfen lassen.
            Zwiebel fein würfeln und mit dem Öl unterheben.
            10 Minuten ziehen lassen.
            #salat
            """)
        #expect(recipe.title == "Schneller Bohnensalat")
        #expect(recipe.servings == nil)
        #expect(recipe.ingredients.map(\.name) == ["Dose weiße Bohnen", "rote Zwiebel", "Olivenöl", "Salz und Pfeffer"])
        #expect(recipe.steps.count == 3)
        #expect(recipe.steps.last?.timerSeconds == 600)
    }

    @Test func readsSingleLineText() {
        let recipe = RuleBasedExtractor.extract(
            from: "Bananenbrot Zutaten: 3 reife Bananen, 200 g Mehl, 0,1 l Milch, Zimt. Zubereitung: Bananen zerdrücken. Mehl und Milch einrühren. Bei 180 °C ca. 50 Min. backen."
        )
        #expect(recipe.title == "Bananenbrot")
        #expect(recipe.ingredients.map(\.name) == ["reife Bananen", "Mehl", "Milch", "Zimt"])
        #expect(recipe.ingredients.map(\.amount) == [3, 200, 0.1, nil])
        #expect(recipe.steps.map(\.text) == ["Bananen zerdrücken.", "Mehl und Milch einrühren.", "Bei 180 °C ca. 50 Min. backen."])
        #expect(recipe.steps.last?.timerSeconds == 3000)
    }

    @Test func skipsMetadataAndSubheadings() {
        let recipe = RuleBasedExtractor.extract(from: """
            Rezept: Gemüsequiche
            Zubereitungszeit: 60 Minuten
            Portionen: 6
            ZUTATEN
            Für den Teig:
            200 g Mehl
            100 g Butter
            Für die Füllung:
            3 Eier
            1 Stange Lauch
            ZUBEREITUNG
            Zutaten für den Teig verkneten.
            Lauch schneiden, mit den Eiern mischen und auf den Teig geben.
            40 Minuten backen.
            Nährwerte:
            Fett: 20 g
            """)
        #expect(recipe.title == "Gemüsequiche")
        #expect(recipe.servings == 6)
        #expect(recipe.ingredients.map(\.name) == ["Mehl", "Butter", "Eier", "Stange Lauch"])
        #expect(recipe.steps.count == 3)
        #expect(recipe.steps.first?.text == "Zutaten für den Teig verkneten.")
    }

    @Test func splitsOnlyRealLists() {
        let recipe = RuleBasedExtractor.extract(from: "Zutaten\n1 Zwiebel, gewürfelt\n0,5 l Brühe\n2 Möhren, 1 Lauch\n")
        #expect(recipe.ingredients.map(\.name) == ["Zwiebel, gewürfelt", "Brühe", "Möhren", "Lauch"])
    }

    @Test(arguments: ["", "Heute war ein schöner Tag am See.", "Schaut mal, was ich gefunden habe! 😍 #lecker"])
    func rejectsTextWithoutRecipe(text: String) {
        #expect(!RuleBasedExtractor.extract(from: text).isPlausible)
    }
}
