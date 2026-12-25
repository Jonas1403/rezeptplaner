import Core
import DesignSystem
import SwiftData
import SwiftUI

/// Tag und Portionen eines geplanten Gerichts, zum Einplanen und zum Ändern.
struct MealFormView: View {
    let recipeTitle: String
    let actionTitle: String
    let showsCancel: Bool
    let onSave: (Date, Int) throws -> Void
    let onDone: () -> Void
    @State private var day: Date
    @State private var servings: Int
    @State private var saveError: String?

    init(
        recipeTitle: String,
        actionTitle: String,
        day: Date,
        servings: Int,
        showsCancel: Bool,
        onSave: @escaping (Date, Int) throws -> Void,
        onDone: @escaping () -> Void
    ) {
        self.recipeTitle = recipeTitle
        self.actionTitle = actionTitle
        self.showsCancel = showsCancel
        self.onSave = onSave
        self.onDone = onDone
        _day = State(initialValue: day)
        _servings = State(initialValue: max(1, servings))
    }

    var body: some View {
        Form {
            Section {
                Text(recipeTitle)
                    .font(AppFont.cardTitle)
                DatePicker("Tag", selection: $day, displayedComponents: .date)
                    .frame(minHeight: TapTarget.minimum)
                ServingsStepper(servings: $servings, in: ServingScaler.range(including: servings))
            }
        }
        .navigationTitle(actionTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", systemImage: "xmark", action: onDone)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern", action: save)
            }
        }
        .saveErrorAlert($saveError)
    }

    private func save() {
        do {
            try onSave(day, servings)
            onDone()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Rezept auswählen und für einen Tag einplanen.
struct AddMealView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Recipe.title) private var recipes: [Recipe]
    @State private var query = ""
    private let day: Date

    init(day: Date) {
        self.day = day
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Gericht auswählen")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $query, prompt: "Titel oder Zutat")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Abbrechen", systemImage: "xmark") { dismiss() }
                    }
                }
                .navigationDestination(for: Recipe.self) { recipe in
                    MealFormView(
                        recipeTitle: recipe.title,
                        actionTitle: "Einplanen",
                        day: day,
                        servings: recipe.servings,
                        showsCancel: false,
                        onSave: { day, servings in
                            try withAnimation(reduceMotion ? nil : Motion.standard) {
                                try modelContext.plan(recipe, on: day, servings: servings)
                            }
                        },
                        onDone: { dismiss() }
                    )
                }
        }
    }

    @ViewBuilder private var content: some View {
        let results = RecipeSearch.filter(recipes, query: query)
        if recipes.isEmpty {
            EmptyState(
                "Noch keine Rezepte",
                systemImage: "book",
                message: "Lege zuerst im Tab „Rezepte“ ein Rezept an."
            )
        } else if results.isEmpty {
            EmptyState(
                "Keine Treffer",
                systemImage: "magnifyingglass",
                message: "Kein Titel und keine Zutat passt zu „\(query)“."
            )
        } else {
            List(results) { recipe in
                NavigationLink(value: recipe) {
                    VStack(alignment: .leading, spacing: Spacing.xSmall) {
                        Text(recipe.title)
                            .font(AppFont.body)
                        Text(ServingScaler.text(recipe.servings))
                            .font(AppFont.metadata)
                            .foregroundStyle(AppColor.secondaryText)
                    }
                    .frame(minHeight: TapTarget.minimum)
                }
            }
        }
    }
}
