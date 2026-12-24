import Core
import Foundation

struct LoadedResource: Sendable {
    var data: Data
    /// Adresse nach Weiterleitungen.
    var url: URL
    var mimeType: String?
}

/// Führt Link, Text und Screenshot zu einem Rezeptentwurf zusammen.
public struct RecipeImporter: RecipeImporting {
    /// Alles, was Netz, Sprachmodell oder Bildverarbeitung braucht. In Tests ersetzbar.
    struct Services: Sendable {
        var load: @Sendable (_ url: URL, _ maxBytes: Int) async throws -> LoadedResource
        var extractWithModel: @Sendable (String) async throws -> ModelRecipe
        var recognizeText: @Sendable (Data) async throws -> String
        var thumbnail: @Sendable (Data) -> Data?
    }

    static let maxPageBytes = 5_000_000
    static let maxImageBytes = 15_000_000

    private let services: Services

    public init() {
        self.init(services: .live)
    }

    init(services: Services) {
        self.services = services
    }

    public func importRecipe(from source: ImportSource) async throws -> RecipeDraft {
        try await importResult(from: source).draft
    }

    /// Wie `importRecipe`, zusätzlich mit Hinweisen für die Vorschau. Wirft `ImportError` oder `CancellationError`.
    func importResult(from source: ImportSource) async throws -> ImportResult {
        switch source {
        case .url(let url):
            return try await importPage(url)
        case .text(let text, let sourceURL):
            return try await importText(text, sourceURL: sourceURL)
        case .image(let data):
            guard !data.isEmpty else { throw ImportError.unreadableImage }
            let text = try await services.recognizeText(data)
            guard text.contains(where: \.isLetter) else { throw ImportError.noTextInImage }
            return ImportResult(try await extract(from: text), sourceURL: nil)
        }
    }

    // MARK: Webseite

    private func importPage(_ original: URL) async throws -> ImportResult {
        guard let url = WebLink.normalized(original) else { throw ImportError.unsupportedLink }
        guard !WebLink.isInstagram(url) else { throw ImportError.instagramLink }

        let page = try await services.load(url, Self.maxPageBytes)
        guard page.data.count <= Self.maxPageBytes else { throw ImportError.tooLarge }
        if let type = page.mimeType?.lowercased(), !type.contains("html"), !type.contains("xml"), type != "text/plain" {
            throw ImportError.notAWebPage
        }
        guard let html = String(data: page.data, encoding: .utf8) ?? String(data: page.data, encoding: .windowsCP1252),
              let result = JSONLDRecipeParser.parse(html: html, baseURL: page.url) else { throw ImportError.noRecipeOnPage }

        return ImportResult(result.recipe, sourceURL: page.url, imageData: try await loadImage(result.imageURL))
    }

    /// Ein fehlendes Bild verhindert den Import nicht.
    private func loadImage(_ url: URL?) async throws -> Data? {
        guard let url = url.flatMap(WebLink.normalized), !WebLink.isInstagram(url) else { return nil }
        let image = try? await services.load(url, Self.maxImageBytes)
        try Task.checkCancellation()
        guard let image, image.data.count <= Self.maxImageBytes else { return nil }
        return services.thumbnail(image.data)
    }

    // MARK: Text

    private func importText(_ text: String, sourceURL: URL?) async throws -> ImportResult {
        let (foundLinks, content) = WebLink.split(text)
        let links = [sourceURL].compactMap { $0 } + foundLinks
        guard !content.isEmpty || !links.isEmpty else { throw ImportError.emptyInput }

        // Enthält der Text selbst ein Rezept, ist der Link nur die Quelle.
        let page = links.first { !WebLink.isInstagram($0) }
        if RuleBasedExtractor.extract(from: content).isPlausible || (page == nil && !content.isEmpty) {
            do {
                return ImportResult(try await extract(from: content), sourceURL: links.first)
            } catch ImportError.noRecipeInText where !links.isEmpty {
                throw ImportError.instagramLink
            }
        }
        guard let page else { throw ImportError.instagramLink }
        return try await importPage(page)
    }

    /// Sprachmodell, wenn verfügbar und durch den Text gedeckt, sonst Regeln.
    private func extract(from text: String) async throws -> ExtractedRecipe {
        let rules = RuleBasedExtractor.extract(from: text)
        let generated = try? await services.extractWithModel(text)
        try Task.checkCancellation()

        if let generated, var model = ModelResultValidator.validate(generated, against: text), model.isPlausible,
           model.amountCount >= rules.amountCount, !model.steps.isEmpty || rules.steps.isEmpty {
            model.title = model.title ?? rules.title
            model.servings = rules.servings ?? model.servings
            return model
        }
        guard rules.isPlausible else { throw ImportError.noRecipeInText }
        return rules
    }
}
