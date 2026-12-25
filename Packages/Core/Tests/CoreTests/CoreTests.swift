import Foundation
import SwiftData
import Testing
@testable import Core

@Test func draftDefaultsToTwoServings() {
    #expect(RecipeDraft(title: "Test").servings == 2)
}

@MainActor
@Test func recipeSurvivesSaveAndFetch() throws {
    let container = try Persistence.makeContainer(inMemory: true)
    var draft = DemoData.drafts[0]
    draft.imageData = Data([1, 2, 3])
    draft.steps[1].thermo = ThermoStep(seconds: 60)
    container.mainContext.insert(Recipe(draft: draft))
    try container.mainContext.save()

    let recipe = try #require(try ModelContext(container).fetch(FetchDescriptor<Recipe>()).first)
    #expect(recipe.ingredients == draft.ingredients)
    #expect(recipe.steps == draft.steps)
    #expect(recipe.imageData == draft.imageData)
}

@MainActor
@Test func deletingRecipeRemovesPlannedMeals() throws {
    let container = try Persistence.makeContainer(inMemory: true)
    let context = container.mainContext
    let recipe = Recipe(draft: DemoData.drafts[0])
    context.insert(recipe)
    context.insert(PlannedMeal(day: .now, servings: 2, recipe: recipe))
    try context.save()

    context.delete(recipe)
    try context.save()
    #expect(try context.fetchCount(FetchDescriptor<PlannedMeal>()) == 0)
}

@MainActor
@Test func demoDataFillsRecipesAndPlan() throws {
    let container = try Persistence.makeContainer(inMemory: true)
    DemoData.insert(into: container.mainContext)
    try container.mainContext.save()
    #expect(try container.mainContext.fetchCount(FetchDescriptor<Recipe>()) == DemoData.drafts.count)
    #expect(try container.mainContext.fetchCount(FetchDescriptor<PlannedMeal>()) == 4)
}

@Test func pendingImportsAreTakenInOrder() throws {
    let suite = "test-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let first = PendingImport(text: "Erstes")
    let second = PendingImport(text: "Zweites")

    #expect(PendingImportStore.save(first, in: defaults))
    #expect(PendingImportStore.save(second, in: defaults))
    #expect(PendingImportStore.take(from: defaults) == first)
    #expect(PendingImportStore.take(from: defaults) == second)
    #expect(PendingImportStore.take(from: defaults) == nil)
}
