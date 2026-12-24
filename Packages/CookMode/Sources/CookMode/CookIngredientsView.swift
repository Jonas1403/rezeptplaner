import Core
import DesignSystem
import SwiftUI

struct CookIngredientsView: View {
    @Environment(\.dismiss) private var dismiss
    let ingredients: [Ingredient]
    let originalServings: Int
    let servings: Int

    var body: some View {
        NavigationStack {
            Group {
                if ingredients.isEmpty {
                    EmptyState("Keine Zutaten", systemImage: "carrot", message: "Für dieses Rezept sind keine Zutaten eingetragen.")
                } else {
                    List {
                        Section(servings == 1 ? "Für 1 Portion" : "Für \(servings) Portionen") {
                            ForEach(ingredients) { ingredient in
                                IngredientRow(
                                    name: ingredient.name,
                                    amount: IngredientAmount.text(for: ingredient, from: originalServings, to: servings)
                                )
                            }
                        }
                    }
                }
            }
            .navigationTitle("Zutaten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
