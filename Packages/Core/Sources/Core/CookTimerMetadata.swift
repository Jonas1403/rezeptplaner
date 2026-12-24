import AlarmKit

/// Beschreibt einen Küchentimer für die Live-Aktivität. App und Widget-Extension brauchen denselben Typ.
public struct CookTimerMetadata: AlarmMetadata {
    public let recipeTitle: String
    /// 1-basiert, für die Anzeige.
    public let stepNumber: Int

    public init(recipeTitle: String, stepNumber: Int) {
        self.recipeTitle = recipeTitle
        self.stepNumber = stepNumber
    }
}
