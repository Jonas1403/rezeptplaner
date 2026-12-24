import Foundation
import Testing
@testable import Importer

@Suite struct JSONLDRecipeParserTests {
    private let base = URL(string: "https://kueche.example/rezepte/linsen")!

    private func parse(_ json: String, attributes: String = #"type="application/ld+json""#) -> JSONLDRecipeParser.Result? {
        JSONLDRecipeParser.parse(html: "<html><head><script \(attributes)>\(json)</script></head></html>", baseURL: base)
    }

    @Test func readsSimpleRecipe() throws {
        let result = try #require(parse("""
            {"@context": "https://schema.org", "@type": "Recipe", "name": "Linsen &amp; Spätzle", "recipeYield": "4 Portionen",
             "image": "/bilder/linsen.jpg",
             "recipeIngredient": ["250 g Linsen", "1 Zwiebel", "&frac12; TL Salz", "Für die Spätzle:", "3 Eier"],
             "recipeInstructions": "<p>Linsen waschen.</p><p>Alles 25 Minuten kochen.</p>"}
            """))
        #expect(result.recipe.title == "Linsen & Spätzle")
        #expect(result.recipe.servings == 4)
        #expect(result.recipe.ingredients.map(\.name) == ["Linsen", "Zwiebel", "Salz", "Eier"])
        #expect(result.recipe.ingredients[2].amount == 0.5)
        #expect(result.recipe.steps.map(\.text) == ["Linsen waschen.", "Alles 25 Minuten kochen."])
        #expect(result.recipe.steps.map(\.timerSeconds) == [nil, 1500])
        #expect(result.imageURL?.absoluteString == "https://kueche.example/bilder/linsen.jpg")
    }

    @Test func readsGraphWithSectionsAndReferencedImage() throws {
        let result = try #require(parse("""
            {"@graph": [
              {"@type": "WebPage", "name": "Startseite"},
              {"@type": "ImageObject", "@id": "#bild", "url": "https://kueche.example/torte.jpg"},
              {"@type": ["Article", "Recipe"], "name": "Beerentorte", "recipeYield": ["12", "12 Stücke"], "image": {"@id": "#bild"},
               "recipeIngredient": ["200 g Beeren", "100 g Zucker"],
               "recipeInstructions": [
                 {"@type": "HowToSection", "name": "Boden", "itemListElement": [
                   {"@type": "HowToStep", "text": "Teig kneten."},
                   {"@type": "HowToStep", "text": "Teig backen.", "performTime": "PT20M"}]},
                 {"@type": "HowToSection", "name": "Belag", "itemListElement": {"@type": "HowToStep", "name": "Beeren verteilen."}}]}
            ]}
            """))
        #expect(result.recipe.title == "Beerentorte")
        #expect(result.recipe.servings == 12)
        #expect(result.recipe.steps.map(\.text) == ["Boden: Teig kneten.", "Teig backen.", "Belag: Beeren verteilen."])
        #expect(result.recipe.steps[1].timerSeconds == 1200)
        #expect(result.imageURL?.absoluteString == "https://kueche.example/torte.jpg")
    }

    @Test func picksMostCompleteRecipeFromArray() throws {
        let result = try #require(parse("""
            [{"@type": "Recipe", "name": "Verwandtes Rezept", "recipeIngredient": ["1 Apfel"]},
             {"@type": "http://schema.org/Recipe", "name": "Apfelmus", "recipeYield": 3,
              "recipeIngredient": ["1 kg Äpfel", "2 EL Zucker"], "recipeInstructions": ["Äpfel schälen.", "Äpfel weich kochen."],
              "image": [{"@type": "ImageObject", "contentUrl": "//cdn.example/mus.jpg"}]}]
            """))
        #expect(result.recipe.title == "Apfelmus")
        #expect(result.recipe.servings == 3)
        #expect(result.recipe.steps.count == 2)
        #expect(result.imageURL?.absoluteString == "https://cdn.example/mus.jpg")
    }

    @Test func toleratesRawLineBreaksAndCDATA() throws {
        let json = "//<![CDATA[\n{\"@type\": \"Recipe\", \"name\": \"Brot\", \"recipeIngredient\": [\"500 g Mehl\"], \"recipeInstructions\": \"Kneten.\nBacken.\"}\n//]]>"
        let result = try #require(parse(json, attributes: "class=x TYPE='application/ld+json'"))
        #expect(result.recipe.title == "Brot")
        #expect(result.recipe.steps.first?.text == "Kneten. Backen.")
    }

    @Test(arguments: [
        #"{"@type": "Article", "name": "Kein Rezept"}"#,
        #"{"@type": "Recipe", "name": "Leer"}"#,
        "{kaputt",
        "",
    ])
    func returnsNilWithoutRecipe(json: String) {
        #expect(parse(json) == nil)
    }

    @Test(arguments: [
        (JSONValue.string("Für 4-6 Personen"), 4), (.string("1 Blech"), 1), (.number(8), 8),
        (.object(["@type": .string("QuantitativeValue"), "value": .string("5")]), 5), (.array([.string("2"), .string("2 Portionen")]), 2),
    ])
    func readsYieldVariants(value: JSONValue, servings: Int) {
        #expect(JSONLDRecipeParser.servings(from: value) == servings)
    }

    @Test func decodesDoubleEncodedHTML() {
        #expect(HTMLText.plain("K&uuml;rbis &amp;amp; K&#228;se&nbsp;&lt;b&gt;fein&lt;/b&gt;<br/>bei &#x31;80&deg;C") == "Kürbis & Käse fein\nbei 180°C")
    }
}
