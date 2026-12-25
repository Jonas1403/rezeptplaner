import Core
import DesignSystem
import SwiftData
import SwiftUI

/// Der Aufrufer stellt den `NavigationStack`.
public struct RecipeDetailView<CookDestination: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var servings: Int
    @State private var isCooking = false
    @State private var isEditing = false
    /// Das Launch-Argument `-showPlanSheet YES` öffnet das Sheet sofort, nur für CI-Screenshots.
    @State private var isPlanning = UserDefaults.standard.bool(forKey: "showPlanSheet")
    @State private var deletion: RecipeDeletion?
    private let recipe: Recipe
    private let cookDestination: ((Recipe, Int) -> CookDestination)?

    public init(recipe: Recipe, @ViewBuilder cookDestination: @escaping (Recipe, Int) -> CookDestination) {
        self.recipe = recipe
        self.cookDestination = cookDestination
        _servings = State(initialValue: max(1, recipe.servings))
    }

    public var body: some View {
        if recipe.isAvailable {
            content
        } else {
            EmptyState("Rezept gelöscht", systemImage: "trash", message: "Dieses Rezept gibt es nicht mehr.")
        }
    }

    private var content: some View {
        List {
            header
            ingredients
            steps
            source
        }
        .navigationTitle("Rezept")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Bearbeiten", systemImage: "pencil") { isEditing = true }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu("Weitere Aktionen", systemImage: "ellipsis") {
                    Button("Rezept löschen", systemImage: "trash", role: .destructive) {
                        deletion = RecipeDeletion(recipe)
                    }
                }
            }
        }
        .navigationDestination(isPresented: $isCooking) {
            if let cookDestination {
                cookDestination(recipe, servings)
            }
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                RecipeEditView(recipe: recipe)
            }
        }
        .sheet(isPresented: $isPlanning) {
            NavigationStack {
                MealFormView(
                    recipeTitle: recipe.title,
                    actionTitle: "Einplanen",
                    day: .now,
                    servings: servings,
                    showsCancel: true,
                    onSave: { day, servings in
                        try modelContext.plan(recipe, on: day, servings: servings)
                    },
                    onDone: { isPlanning = false }
                )
            }
        }
        .recipeDeletionAlert($deletion) { dismiss() }
        .onChange(of: recipe.servings) { _, newValue in
            servings = max(1, newValue)
        }
    }

    private var header: some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.large) {
                if let imageData = recipe.imageData {
                    RecipeImage(data: imageData)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                }
                Text(recipe.title)
                    .font(AppFont.screenTitle)
                    .accessibilityAddTraits(.isHeader)
                actions
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Ohne Einzug schneidet die abgerundete Ecke der Listenzeile den Titel an.
            .listRowInsets(EdgeInsets(
                top: Spacing.small,
                leading: Spacing.large,
                bottom: Spacing.small,
                trailing: Spacing.large
            ))
            .listRowBackground(Color.clear)
        }
    }

    private var actions: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.medium))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
        return layout {
            if cookDestination != nil {
                Button {
                    isCooking = true
                } label: {
                    Label("Kochen", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .primaryActionStyle()
                .disabled(recipe.steps.isEmpty)
            }
            Button {
                isPlanning = true
            } label: {
                Label("Einplanen", systemImage: "calendar.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private var ingredients: some View {
        Section {
            ServingsStepper(servings: $servings, in: ServingScaler.range(including: max(recipe.servings, servings)))
            if recipe.ingredients.isEmpty {
                Text("Keine Zutaten eingetragen.")
                    .foregroundStyle(AppColor.secondaryText)
            }
            let factor = ServingScaler.factor(from: recipe.servings, to: servings)
            ForEach(recipe.ingredients) { ingredient in
                IngredientRow(name: ingredient.name, amount: ingredient.scaled(by: factor).quantityText)
            }
        } header: {
            SectionTitle("Zutaten")
        } footer: {
            if recipe.servings > 0, servings != recipe.servings {
                Text("Umgerechnet. Das Rezept ist für \(ServingScaler.text(recipe.servings)) angelegt.")
                    .foregroundStyle(AppColor.secondaryText)
            }
        }
    }

    private var steps: some View {
        Section {
            if recipe.steps.isEmpty {
                Text("Keine Schritte eingetragen.")
                    .foregroundStyle(AppColor.secondaryText)
            }
            ForEach(Array(recipe.steps.enumerated()), id: \.element.id) { index, step in
                StepView(number: index + 1, text: step.text) {
                    if let seconds = step.timerSeconds, seconds > 0 {
                        Label(DurationText.spoken(seconds: seconds), systemImage: "timer")
                            .font(AppFont.metadata)
                            .foregroundStyle(AppColor.secondaryText)
                    }
                }
                .padding(.vertical, Spacing.xSmall)
            }
        } header: {
            SectionTitle("Zubereitung")
        }
    }

    @ViewBuilder private var source: some View {
        if let url = recipe.sourceURL, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            Section {
                Link(destination: url) {
                    Label(url.host() ?? url.absoluteString, systemImage: "safari")
                        .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                }
                .accessibilityHint("Öffnet die Originalseite")
            } header: {
                SectionTitle("Quelle")
            }
        }
    }
}

extension RecipeDetailView where CookDestination == EmptyView {
    /// Ohne Kochmodus, für den Wochenplan. Zeigt gleich die geplanten Portionen.
    init(recipe: Recipe, servings: Int) {
        self.recipe = recipe
        cookDestination = nil
        _servings = State(initialValue: max(1, servings))
    }
}
