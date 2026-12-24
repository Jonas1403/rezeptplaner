import Core
import DesignSystem
import SwiftData
import SwiftUI

public struct RecipeLibraryView<CookDestination: View>: View {
    @Query(sort: \Recipe.createdAt, order: .reverse) private var recipes: [Recipe]
    private let onAddRecipe: () -> Void
    private let cookDestination: (Recipe) -> CookDestination

    public init(onAddRecipe: @escaping () -> Void, @ViewBuilder cookDestination: @escaping (Recipe) -> CookDestination) {
        self.onAddRecipe = onAddRecipe
        self.cookDestination = cookDestination
    }

    public var body: some View {
        NavigationStack {
            List(recipes) { recipe in
                NavigationLink(recipe.title) { cookDestination(recipe) }
            }
            .overlay {
                if recipes.isEmpty {
                    EmptyState("Noch keine Rezepte", systemImage: "book", message: "Füge dein erstes Rezept hinzu.")
                }
            }
            .navigationTitle("Rezepte")
            .toolbar {
                Button("Rezept hinzufügen", systemImage: "plus", action: onAddRecipe)
            }
        }
    }
}

public struct WeekPlanView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            EmptyState("Wochenplan", systemImage: "calendar", message: "Noch nichts geplant.")
                .navigationTitle("Woche")
        }
    }
}

public struct ShoppingListView: View {
    public init() {}

    public var body: some View {
        NavigationStack {
            EmptyState("Einkaufsliste", systemImage: "cart", message: "Die Liste ist leer.")
                .navigationTitle("Einkauf")
        }
    }
}
