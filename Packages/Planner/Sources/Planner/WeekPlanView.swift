import Core
import DesignSystem
import SwiftData
import SwiftUI

public struct WeekPlanView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \PlannedMeal.day) private var meals: [PlannedMeal]
    @State private var week = PlanWeek(containing: .now)
    @State private var addRequest: AddMealRequest?
    @State private var editedMeal: PlannedMeal?
    @State private var saveError: String?

    public init() {}

    public var body: some View {
        let days = week.schedule(meals.filter { $0.recipe != nil }) { $0.day }
        NavigationStack {
            List {
                Section {
                    WeekSwitcher(week: $week)
                } footer: {
                    if days.allSatisfy({ $0.meals.isEmpty }) {
                        Text("Für diese Woche ist noch nichts geplant. Füge bei einem Tag ein Gericht hinzu.")
                            .foregroundStyle(AppColor.secondaryText)
                    }
                }
                ForEach(days) { day in
                    section(day)
                }
            }
            .navigationTitle("Woche")
            .navigationDestination(for: MealDestination.self) { destination in
                RecipeDetailView(recipe: destination.recipe, servings: destination.servings)
            }
            .sheet(item: $addRequest) { request in
                AddMealView(day: request.day)
            }
            .sheet(item: $editedMeal) { meal in
                NavigationStack {
                    MealFormView(
                        recipeTitle: meal.recipe?.title ?? "",
                        actionTitle: "Planung ändern",
                        day: meal.day,
                        servings: meal.servings,
                        showsCancel: true,
                        onSave: { day, servings in
                            try withAnimation(reduceMotion ? nil : Motion.standard) {
                                meal.day = week.mealDate(on: day)
                                meal.servings = servings
                                try modelContext.saveOrRollback()
                            }
                        },
                        onDone: { editedMeal = nil }
                    )
                }
            }
            .saveErrorAlert($saveError)
            .task {
                // `-showEditMealSheet YES` öffnet das Sheet sofort, nur für CI-Screenshots.
                if UserDefaults.standard.bool(forKey: "showEditMealSheet") {
                    editedMeal = meals.first { week.contains($0.day) }
                }
            }
        }
    }

    private func section(_ day: PlanDay<PlannedMeal>) -> some View {
        let dayText = week.dayText(day.date)
        return Section {
            ForEach(day.meals) { meal in
                if let recipe = meal.recipe {
                    row(meal, recipe: recipe)
                }
            }
            Button {
                addRequest = AddMealRequest(day: day.date)
            } label: {
                Label("Gericht hinzufügen", systemImage: "plus")
                    .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Gericht hinzufügen, \(dayText)")
        } header: {
            SectionTitle(week.calendar.isDateInToday(day.date) ? "Heute, \(dayText)" : dayText)
        }
    }

    private func row(_ meal: PlannedMeal, recipe: Recipe) -> some View {
        NavigationLink(value: MealDestination(recipe: recipe, servings: meal.servings)) {
            HStack(spacing: Spacing.medium) {
                VStack(alignment: .leading, spacing: Spacing.xSmall) {
                    Text(recipe.title)
                        .font(AppFont.cardTitle)
                    Text(ServingScaler.text(meal.servings))
                        .font(AppFont.metadata)
                        .foregroundStyle(AppColor.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Menu {
                    editButton(meal)
                    removeButton(meal)
                } label: {
                    Label("Aktionen für \(recipe.title)", systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: TapTarget.minimum, minHeight: TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }
        }
        .swipeActions(edge: .trailing) {
            removeButton(meal)
            editButton(meal)
        }
    }

    private func editButton(_ meal: PlannedMeal) -> some View {
        Button("Ändern oder verschieben", systemImage: "calendar") { editedMeal = meal }
    }

    private func removeButton(_ meal: PlannedMeal) -> some View {
        Button("Entfernen", systemImage: "trash", role: .destructive) { remove(meal) }
    }

    private func remove(_ meal: PlannedMeal) {
        guard meal.isAvailable else { return }
        do {
            try withAnimation(reduceMotion ? nil : Motion.standard) {
                modelContext.delete(meal)
                try modelContext.saveOrRollback()
            }
        } catch {
            saveError = error.localizedDescription
        }
    }
}

private struct AddMealRequest: Identifiable {
    let day: Date
    var id: Date { day }
}

private struct MealDestination: Hashable {
    let recipe: Recipe
    let servings: Int
}
