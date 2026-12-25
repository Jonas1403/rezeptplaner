import Core
import Foundation
import Testing
@testable import Importer

@Suite struct RecipeImporterTests {
    private struct NoModel: Error {}

    private static let page = """
        <script type="application/ld+json">{"@type": "Recipe", "name": "Ofenkürbis", "recipeYield": "2 Portionen",
        "image": "https://kueche.example/k.jpg", "recipeIngredient": ["1 Kürbis", "2 EL Öl"],
        "recipeInstructions": ["Kürbis schneiden.", "30 Minuten backen."]}</script>
        """
    private static let text = "Reissalat\nZutaten:\n200 g Reis\n1 Gurke\nZubereitung:\nReis kochen.\nGurke würfeln und mischen."

    /// Ohne Angaben schlägt jeder Dienst fehl, Tests sehen so auch unerwünschte Netzzugriffe.
    private func importer(
        load: @escaping @Sendable (URL, Int) async throws -> LoadedResource = { url, _ in
            Issue.record("Unerwarteter Abruf von \(url)")
            throw ImportError.connectionFailed
        },
        model: @escaping @Sendable (String) async throws -> ModelRecipe = { _ in throw NoModel() },
        recognize: @escaping @Sendable (Data) async throws -> String = { _ in "" }
    ) -> RecipeImporter {
        RecipeImporter(services: .init(load: load, extractWithModel: model, recognizeText: recognize, thumbnail: { $0 }))
    }

    private static func html(_ text: String, mimeType: String = "text/html") -> @Sendable (URL, Int) async throws -> LoadedResource {
        { url, _ in
            url.pathExtension == "jpg"
                ? LoadedResource(data: Data([1, 2]), url: url, mimeType: "image/jpeg")
                : LoadedResource(data: Data(text.utf8), url: url, mimeType: mimeType)
        }
    }

    @Test func importsPageOverHTTPS() async throws {
        let result = try await importer(load: Self.html(Self.page)).importResult(from: .url(URL(string: "http://kueche.example/kuerbis")!))
        #expect(result.draft.title == "Ofenkürbis")
        #expect(result.draft.servings == 2)
        #expect(result.draft.sourceURL?.absoluteString == "https://kueche.example/kuerbis")
        #expect(result.draft.imageData == Data([1, 2]))
        #expect(result.hints.isEmpty)
    }

    @Test func importsPageWithoutImage() async throws {
        let page = Self.html(Self.page)
        let draft = try await importer(load: { url, limit in
            if url.pathExtension == "jpg" { throw ImportError.pageNotFound }
            return try await page(url, limit)
        }).importRecipe(from: .url(URL(string: "https://kueche.example/kuerbis")!))
        #expect(draft.title == "Ofenkürbis")
        #expect(draft.imageData == nil)
    }

    @Test(arguments: ["https://www.instagram.com/p/abc/", "https://instagr.am/p/abc", "http://instagram.com/reel/abc"])
    func neverLoadsInstagram(link: String) async {
        let url = URL(string: link)!
        await #expect(throws: ImportError.instagramLink) { try await importer().importRecipe(from: .url(url)) }
        await #expect(throws: ImportError.instagramLink) { try await importer().importRecipe(from: .text(link, sourceURL: nil)) }
        await #expect(throws: ImportError.instagramLink) { try await importer().importRecipe(from: .text("Schau mal!", sourceURL: url)) }
    }

    @Test(arguments: ["file:///etc/hosts", "ftp://kueche.example/a", "rezept"])
    func rejectsOtherSchemes(link: String) async {
        await #expect(throws: ImportError.unsupportedLink) { try await importer().importRecipe(from: .url(URL(string: link)!)) }
    }

    @Test func reportsPageProblems() async {
        let url = URL(string: "https://kueche.example/a")!
        await #expect(throws: ImportError.noRecipeOnPage) {
            try await importer(load: Self.html("<p>Hallo</p>")).importRecipe(from: .url(url))
        }
        await #expect(throws: ImportError.notAWebPage) {
            try await importer(load: Self.html("%PDF", mimeType: "application/pdf")).importRecipe(from: .url(url))
        }
        await #expect(throws: ImportError.tooLarge) {
            try await importer(load: { url, limit in
                LoadedResource(data: Data(count: limit + 1), url: url, mimeType: "text/html")
            }).importRecipe(from: .url(url))
        }
        await #expect(throws: ImportError.offline) {
            try await importer(load: { _, _ in throw ImportError.offline }).importRecipe(from: .url(url))
        }
    }

    @Test func prefersRecipeTextOverLink() async throws {
        let post = URL(string: "https://www.instagram.com/p/abc/")!
        let result = try await importer().importResult(from: .text(Self.text + "\nhttps://blog.example/reis", sourceURL: post))
        #expect(result.draft.title == "Reissalat")
        #expect(result.draft.ingredients.count == 2)
        #expect(result.draft.sourceURL == post)
        #expect(result.hints == [.missingServings])
    }

    @Test func followsLinkInShortText() async throws {
        let draft = try await importer(load: Self.html(Self.page))
            .importRecipe(from: .text("Das koche ich morgen: https://kueche.example/kuerbis.", sourceURL: nil))
        #expect(draft.title == "Ofenkürbis")
        #expect(draft.sourceURL?.absoluteString == "https://kueche.example/kuerbis")
    }

    @Test func reportsEmptyAndUselessText() async {
        await #expect(throws: ImportError.emptyInput) { try await importer().importRecipe(from: .text(" \n", sourceURL: nil)) }
        await #expect(throws: ImportError.noRecipeInText) { try await importer().importRecipe(from: .text("Hallo du", sourceURL: nil)) }
    }

    @Test func usesModelOnlyWhenComplete() async throws {
        let complete = ModelRecipe(
            title: "Bunter Reissalat", servings: 9, ingredients: ["200 g Reis", "1 Gurke"], steps: ["Reis kochen.", "Gurke würfeln und mischen."]
        )
        var incomplete = complete
        incomplete.ingredients = ["200 g Reis"]
        let good = try await importer(model: { [complete] _ in complete }).importResult(from: .text(Self.text, sourceURL: nil))
        #expect(good.draft.title == "Bunter Reissalat")
        #expect(good.hints == [.missingServings])
        let fallback = try await importer(model: { [incomplete] _ in incomplete }).importRecipe(from: .text(Self.text, sourceURL: nil))
        #expect(fallback.title == "Reissalat")
        #expect(fallback.ingredients.count == 2)
    }

    @Test func importsScreenshot() async throws {
        let draft = try await importer(recognize: { _ in Self.text }).importRecipe(from: .image(Data([1])))
        #expect(draft.title == "Reissalat")
        #expect(draft.imageData == nil)
        await #expect(throws: ImportError.noTextInImage) { try await importer().importRecipe(from: .image(Data([1]))) }
        await #expect(throws: ImportError.unreadableImage) { try await importer().importRecipe(from: .image(Data())) }
    }

    @Test func joinsAmountColumnWithIngredient() {
        func line(_ text: String, x: Double, y: Double) -> RecognizedLine {
            RecognizedLine(text: text, frame: CGRect(x: x, y: y, width: 0.2, height: 0.04))
        }
        let text = RecognizedLine.joinedText([
            line("Mehl", x: 0.5, y: 0.8), line("Pfannkuchen", x: 0.1, y: 0.9), line("200 g", x: 0.1, y: 0.805), line("Eier", x: 0.1, y: 0.7),
        ])
        #expect(text == "Pfannkuchen\n200 g Mehl\nEier")
    }

    @Test func everyErrorHasHelp() {
        for error in [ImportError.emptyInput, .instagramLink, .offline, .serverError(503), .noRecipeOnPage, .noTextInImage] {
            #expect(error.errorDescription?.isEmpty == false)
            #expect(error.recoverySuggestion?.isEmpty == false)
        }
    }
}
