import Core
import Foundation
import Testing
@testable import Importer

@MainActor
@Suite struct ImportModelTests {
    private struct NoModel: Error {}

    private static let text = "Reissalat\nZutaten:\n200 g Reis\n1 Gurke\nZubereitung:\nReis kochen.\nGurke würfeln und mischen."

    private func model(
        _ pending: PendingImport? = nil,
        load: @escaping @Sendable (URL, Int) async throws -> LoadedResource = { _, _ in throw ImportError.offline }
    ) -> ImportModel {
        ImportModel(pending: pending, importer: RecipeImporter(services: .init(
            load: load, extractWithModel: { _ in throw NoModel() }, recognizeText: { _ in "" }, thumbnail: { $0 }
        )))
    }

    @Test func startsWithInput() {
        let model = model()
        model.startIfPending()
        #expect(model.phase == .input)
        #expect(!model.canImport)
        #expect(!model.hasUnsavedChanges)
    }

    @Test func importsPendingTextOnce() async {
        let post = URL(string: "https://www.instagram.com/p/abc/")!
        let model = model(PendingImport(url: post, text: Self.text))
        #expect(model.phase == .loading)
        model.startIfPending()
        await model.task?.value
        #expect(model.phase == .preview)
        #expect(model.draft.title == "Reissalat")
        #expect(model.draft.sourceURL == post)
        #expect(model.hasUnsavedChanges)

        model.returnToInput()
        model.startIfPending()
        #expect(model.phase == .input)
    }

    @Test func keepsInputAfterFailure() async {
        let model = model()
        model.input = "kueche.example/suppe"
        model.importInput()
        await model.task?.value
        #expect(model.phase == .failed(.offline))
        model.retry()
        #expect(model.phase == .loading)
        await model.task?.value
        #expect(model.phase == .failed(.offline))
        model.returnToInput()
        #expect(model.input == "kueche.example/suppe")
    }

    @Test func cancellingStopsTheRequest() async {
        let (started, continuation) = AsyncStream.makeStream(of: Void.self)
        let model = model(load: { _, _ in
            continuation.yield()
            try await Task.sleep(for: .seconds(60))
            throw ImportError.timeout
        })
        model.input = "https://kueche.example/suppe"
        model.importInput()
        for await _ in started { break }
        let task = model.task
        model.cancelLoading()
        await task?.value
        #expect(model.phase == .input)
        #expect(model.input == "https://kueche.example/suppe")
    }

    /// Beim Übergang ist die alte Seite noch kurz da, ihre Buttons dürfen dann nichts mehr auslösen.
    @Test func lateTapsOnThePreviousPageDoNothing() async {
        let model = model()
        model.input = Self.text
        model.importInput()
        let task = model.task
        model.importInput()
        model.retry()
        model.createManually()
        #expect(model.phase == .loading)
        #expect(model.task == task)

        await task?.value
        model.draft.title = "Reissalat mit Gurke"
        model.cancelLoading()
        model.importInput()
        #expect(model.phase == .preview)
        #expect(model.draft.title == "Reissalat mit Gurke")
    }

    @Test func manualRecipeAsksOnlyAfterChanges() {
        let model = model()
        model.createManually()
        #expect(model.phase == .preview)
        #expect(!model.hasUnsavedChanges)
        model.draft.title = "Brot"
        #expect(model.hasUnsavedChanges)
    }

    @Test(arguments: ["kueche.example/suppe", "www.kueche.example", " https://kueche.example/a \n"])
    func recognizesLinks(input: String) {
        guard case .url(let url) = ImportModel.source(from: input) else {
            Issue.record("Kein Link erkannt")
            return
        }
        #expect(url.scheme == "https")
    }

    @Test(arguments: ["Suppe", "200 g Mehl", "Schau https://kueche.example/a"])
    func recognizesText(input: String) {
        guard case .text = ImportModel.source(from: input) else {
            Issue.record("Kein Text erkannt")
            return
        }
    }
}

@Suite struct PreviewDraftTests {
    private func draft(_ recipe: ExtractedRecipe) -> PreviewDraft { PreviewDraft(ImportResult(recipe, sourceURL: nil)) }

    @Test func keepsUnchangedValues() {
        let ingredients = [Ingredient(name: "Milch", amount: 1.0 / 3, unit: .liter), Ingredient(name: "Salz")]
        let steps = [RecipeStep(text: "Rühren.", timerSeconds: 100)]
        let draft = draft(ExtractedRecipe(title: "Pudding", servings: 3, ingredients: ingredients, steps: steps))
        #expect(draft.ingredients[0].amount.text == "0,333")
        #expect(draft.recipeDraft == RecipeDraft(title: "Pudding", servings: 3, ingredients: ingredients, steps: steps))
        #expect(draft.activeHints.isEmpty)
        #expect(draft.canSave)
    }

    @Test func requiresTitleAndShowsHintsUntilFixed() {
        var draft = draft(ExtractedRecipe(ingredients: [Ingredient(name: "Reis"), Ingredient(name: "Salz")]))
        #expect(draft.title.isEmpty)
        #expect(!draft.canSave)
        #expect(draft.activeHints == [.missingTitle, .missingServings, .missingSteps])
        draft.title = " Reis\npfanne "
        draft.servings += 1
        draft.steps = [PreviewDraft.StepField(RecipeStep(text: "Kochen."))]
        #expect(draft.activeHints.isEmpty)
        #expect(draft.canSave)
        #expect(draft.recipeDraft.title == "Reis pfanne")
    }

    @Test(arguments: [("1,5", 1.5), ("1.234,5", 1234.5), ("½", 0.5), ("1 1/2", 1.5), (" 20 ", 20)])
    func readsGermanNumbers(text: String, value: Double) {
        var draft = PreviewDraft()
        draft.title = "Test"
        draft.ingredients[0].name = "Mehl"
        draft.ingredients[0].amount.text = text
        #expect(draft.canSave)
        #expect(draft.recipeDraft.ingredients.first?.amount == value)
    }

    @Test func reportsInvalidRowsAndDropsEmptyOnes() {
        var draft = PreviewDraft()
        draft.title = "Test"
        #expect(draft.canSave)
        #expect(draft.recipeDraft.ingredients.isEmpty)
        #expect(draft.recipeDraft.steps.isEmpty)
        draft.ingredients[0].amount.text = "2"
        #expect(draft.ingredients[0].problem != nil)
        draft.ingredients[0].name = "Eier"
        draft.steps[0].text = "Kochen."
        draft.steps[0].timer.text = "viel"
        #expect(!draft.canSave)
        draft.steps[0].timer.text = "1,5"
        #expect(draft.canSave)
        #expect(draft.recipeDraft.steps.first?.timerSeconds == 90)
    }
}
