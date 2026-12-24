import Testing
@testable import Core

@Test func draftDefaultsToTwoServings() {
    #expect(RecipeDraft(title: "Test").servings == 2)
}
