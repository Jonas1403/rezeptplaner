import Core
import DesignSystem
import SwiftData
import SwiftUI

public struct RecipeLibraryView<CookDestination: View>: View {
    @Query(sort: \Recipe.createdAt, order: .reverse) private var recipes: [Recipe]
    @State private var query = ""
    @State private var deletion: RecipeDeletion?
    @Namespace private var cardNamespace
    private let onAddRecipe: () -> Void
    private let cookDestination: (Recipe, Int) -> CookDestination

    public init(onAddRecipe: @escaping () -> Void, @ViewBuilder cookDestination: @escaping (Recipe, Int) -> CookDestination) {
        self.onAddRecipe = onAddRecipe
        self.cookDestination = cookDestination
    }

    public var body: some View {
        NavigationStack {
            content
                .navigationTitle("Rezepte")
                .searchable(text: $query, prompt: "Titel oder Zutat")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Rezept hinzufügen", systemImage: "plus", action: onAddRecipe)
                    }
                }
                .navigationDestination(for: Recipe.self) { recipe in
                    RecipeDetailView(recipe: recipe, cookDestination: cookDestination)
                        .navigationTransition(.zoom(sourceID: recipe.id, in: cardNamespace))
                }
                .recipeDeletionAlert($deletion)
        }
    }

    @ViewBuilder private var content: some View {
        let results = RecipeSearch.filter(recipes, query: query)
        if recipes.isEmpty {
            EmptyState(
                "Noch keine Rezepte",
                systemImage: "book",
                message: "Füge dein erstes Rezept hinzu.",
                actionTitle: "Rezept hinzufügen",
                action: onAddRecipe
            )
        } else if results.isEmpty {
            EmptyState(
                "Keine Treffer",
                systemImage: "magnifyingglass",
                message: "Kein Titel und keine Zutat passt zu „\(query)“."
            )
        } else {
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 280), spacing: Spacing.large, alignment: .top)],
                    spacing: Spacing.large
                ) {
                    ForEach(results) { recipe in
                        card(recipe)
                    }
                }
                .padding(Spacing.large)
            }
            .background(AppColor.background)
        }
    }

    private func card(_ recipe: Recipe) -> some View {
        NavigationLink(value: recipe) {
            RecipeCard(
                title: recipe.title,
                subtitle: recipe.sourceURL?.host(),
                metadata: metadata(recipe),
                imageData: recipe.imageData
            )
            .matchedTransitionSource(id: recipe.id, in: cardNamespace) { source in
                source.clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Löschen", systemImage: "trash", role: .destructive) {
                deletion = RecipeDeletion(recipe)
            }
        }
    }

    private func metadata(_ recipe: Recipe) -> [MetadataItem] {
        let count = recipe.ingredients.count
        return [
            MetadataItem(ServingScaler.text(recipe.servings), systemImage: "person.2"),
            MetadataItem(count == 1 ? "1 Zutat" : "\(count) Zutaten", systemImage: "list.bullet"),
        ]
    }
}
