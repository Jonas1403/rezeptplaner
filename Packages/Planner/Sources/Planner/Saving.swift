import Core
import DesignSystem
import Foundation
import SwiftData
import SwiftUI

extension ModelContext {
    /// Speichert sofort. Schlägt das fehl, wird zurückgerollt, damit die Oberfläche den gespeicherten Stand zeigt.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }

    func plan(_ recipe: Recipe, on day: Date, servings: Int) throws {
        let date = PlanWeek(containing: day).mealDate(on: day)
        insert(PlannedMeal(day: date, servings: servings, recipe: recipe))
        try saveOrRollback()
    }
}

extension Recipe {
    /// Gelöschte Modelle dürfen nicht mehr gelesen werden, etwa während die Detailansicht noch ausblendet.
    var isAvailable: Bool {
        !isDeleted && modelContext != nil
    }
}

extension View {
    /// Zeigt einen Speicherfehler, solange `message` gesetzt ist.
    func saveErrorAlert(_ message: Binding<String?>) -> some View {
        modifier(SaveErrorAlert(message: message))
    }

    /// Fragt nach und löscht das Rezept samt Einträgen im Wochenplan.
    func recipeDeletionAlert(_ deletion: Binding<RecipeDeletion?>, onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(RecipeDeletionAlert(deletion: deletion, onDeleted: onDeleted))
    }
}

private struct SaveErrorAlert: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.alert("Nicht gespeichert", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private var isPresented: Binding<Bool> {
        Binding(get: { message != nil }, set: { if !$0 { message = nil } })
    }
}

/// Hält die Texte fest, damit der Dialog nach dem Löschen nicht mehr auf das Modell zugreift.
struct RecipeDeletion {
    let recipe: Recipe
    let message: String

    init(_ recipe: Recipe) {
        self.recipe = recipe
        message = recipe.plannedMeals.isEmpty
            ? "„\(recipe.title)“ wird endgültig gelöscht."
            : "„\(recipe.title)“ wird endgültig gelöscht und aus dem Wochenplan entfernt."
    }
}

private struct RecipeDeletionAlert: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Binding var deletion: RecipeDeletion?
    let onDeleted: () -> Void
    @State private var saveError: String?

    func body(content: Content) -> some View {
        content
            .alert("Rezept löschen?", isPresented: isPresented, presenting: deletion) { deletion in
                Button("Löschen", role: .destructive) { delete(deletion.recipe) }
                Button("Abbrechen", role: .cancel) {}
            } message: { deletion in
                Text(deletion.message)
            }
            .saveErrorAlert($saveError)
    }

    private var isPresented: Binding<Bool> {
        Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } })
    }

    private func delete(_ recipe: Recipe) {
        modelContext.delete(recipe)
        do {
            try modelContext.saveOrRollback()
            onDeleted()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Überschrift eines Listenabschnitts.
struct SectionTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AppFont.sectionTitle)
            .foregroundStyle(.primary)
            .textCase(nil)
    }
}
