import Testing
@testable import CookMode

@Test(arguments: [(-3, 0), (0, 0), (1, 1), (2, 2), (99, 2)])
func clampsInitialStep(initial: Int, expected: Int) {
    #expect(CookProgress(stepCount: 3, initialStep: initial).index == expected)
}

@Test func recipeWithoutStepsIsNeverFinished() {
    var progress = CookProgress(stepCount: 0, initialStep: 5)
    #expect(progress.index == 0)
    progress.advance()
    #expect(!progress.isFinished)
}

@Test func movesThroughStepsToTheEndAndBack() {
    var progress = CookProgress(stepCount: 2)
    #expect(!progress.canGoBack)
    progress.goBack()
    #expect(progress.index == 0)
    progress.advance()
    #expect(progress.isLastStep)
    progress.advance()
    progress.advance()
    #expect(progress.isFinished)
    progress.goBack()
    #expect(progress.isLastStep)
    progress.go(to: 7)
    #expect(progress.index == 1)
    progress.go(to: 0)
    #expect(progress.index == 0)
}
