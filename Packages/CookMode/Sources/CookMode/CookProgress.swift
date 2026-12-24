/// Position im Rezept. Nach dem letzten Schritt folgt der Abschluss.
struct CookProgress: Sendable, Equatable {
    let stepCount: Int
    private(set) var index: Int

    /// `initialStep` ist 0-basiert und wird auf einen vorhandenen Schritt begrenzt.
    init(stepCount: Int, initialStep: Int = 0) {
        self.stepCount = max(0, stepCount)
        index = min(max(0, initialStep), max(0, stepCount - 1))
    }

    var isFinished: Bool { stepCount > 0 && index == stepCount }
    var isLastStep: Bool { index == stepCount - 1 }
    var canGoBack: Bool { index > 0 }

    mutating func advance() {
        index = min(index + 1, stepCount)
    }

    mutating func goBack() {
        index = max(0, index - 1)
    }

    mutating func go(to step: Int) {
        guard (0..<stepCount).contains(step) else { return }
        index = step
    }
}
