import Core
import DesignSystem
import SwiftUI

public struct CookModeView: View {
    private let recipe: Recipe

    public init(recipe: Recipe) {
        self.recipe = recipe
    }

    public var body: some View {
        List(recipe.steps) { step in
            Text(step.text)
        }
        .navigationTitle(recipe.title)
    }
}
