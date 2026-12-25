import Core
import DesignSystem
import SwiftData
import SwiftUI

/// Der Aufrufer stellt den `NavigationStack`, üblicherweise in einem Sheet.
public struct RecipeEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var draft: RecipeEditDraft
    @State private var initialDraft: RecipeEditDraft
    @State private var editMode: EditMode = .inactive
    @State private var asksToDiscard = false
    @State private var saveError: String?
    private let recipe: Recipe

    public init(recipe: Recipe) {
        self.recipe = recipe
        let draft = RecipeEditDraft(recipe)
        _draft = State(initialValue: draft)
        _initialDraft = State(initialValue: draft)
    }

    public var body: some View {
        Form {
            Section {
                TextField("Titel", text: $draft.title, axis: .vertical)
                    .frame(minHeight: TapTarget.minimum)
                ServingsStepper(servings: $draft.servings, in: ServingScaler.range(including: draft.servings))
            } header: {
                SectionTitle("Allgemein")
            } footer: {
                if !draft.hasTitle {
                    ProblemText("Gib einen Titel ein, um zu speichern.")
                }
            }

            Section {
                ForEach($draft.ingredients) { $field in
                    IngredientEditRow(field: $field)
                }
                .onDelete { draft.ingredients.remove(atOffsets: $0) }
                .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
                addButton("Zutat hinzufügen") {
                    draft.ingredients.append(RecipeEditDraft.IngredientField())
                }
            } header: {
                SectionTitle("Zutaten")
            }

            Section {
                ForEach($draft.steps) { $field in
                    StepEditRow(field: $field)
                }
                .onDelete { draft.steps.remove(atOffsets: $0) }
                .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
                addButton("Schritt hinzufügen") {
                    draft.steps.append(RecipeEditDraft.StepField())
                }
            } header: {
                SectionTitle("Zubereitung")
            }
        }
        .environment(\.editMode, $editMode)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Bearbeiten")
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(hasChanges)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Abbrechen", systemImage: "xmark") {
                    if hasChanges { asksToDiscard = true } else { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern", action: save)
                    .disabled(!draft.canSave)
            }
            ToolbarItem(placement: .bottomBar) {
                Button(editMode.isEditing ? "Sortieren beenden" : "Sortieren und löschen") {
                    withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                }
            }
        }
        .alert("Änderungen verwerfen?", isPresented: $asksToDiscard) {
            Button("Verwerfen", role: .destructive) { dismiss() }
            Button("Weiter bearbeiten", role: .cancel) {}
        }
        .saveErrorAlert($saveError)
    }

    private var hasChanges: Bool { draft != initialDraft }

    private func addButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    private func save() {
        guard recipe.isAvailable else {
            saveError = "Das Rezept wurde inzwischen gelöscht."
            return
        }
        draft.apply(to: recipe)
        do {
            try modelContext.saveOrRollback()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

private struct IngredientEditRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var field: RecipeEditDraft.IngredientField

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            TextField("Zutat", text: $field.name, axis: .vertical)
                .frame(minHeight: TapTarget.minimum)
            quantityLayout {
                TextField("Menge", text: $field.amount.text)
                    .keyboardType(.decimalPad)
                    .frame(minHeight: TapTarget.minimum)
                    .accessibilityLabel(spokenLabel("Menge"))
                Picker("Einheit", selection: $field.unit) {
                    Text("Ohne Einheit").tag(IngredientUnit?.none)
                    ForEach(IngredientUnit.allCases, id: \.self) { unit in
                        Text(unit.symbol).tag(IngredientUnit?.some(unit))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(minHeight: TapTarget.minimum)
                .accessibilityLabel(spokenLabel("Einheit"))
            }
            if let problem = field.problem {
                ProblemText(problem)
            }
        }
    }

    /// Nennt die Zutat mit, sonst klingen alle Zeilen gleich.
    private func spokenLabel(_ title: String) -> String {
        let name = field.name.singleLine
        return name.isEmpty ? title : "\(title), \(name)"
    }

    private var quantityLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xSmall))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
    }
}

private struct StepEditRow: View {
    @Binding var field: RecipeEditDraft.StepField

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            TextField("Schritt beschreiben", text: $field.text, axis: .vertical)
                .frame(minHeight: TapTarget.minimum)
            HStack(spacing: Spacing.small) {
                Image(systemName: "timer")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Timer in Minuten", text: $field.timer.text)
                    .keyboardType(.decimalPad)
                    .accessibilityLabel("Timer in Minuten")
                if !field.timer.isBlank {
                    Text("Min.")
                        .foregroundStyle(AppColor.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: TapTarget.minimum)
            if let problem = field.problem {
                ProblemText(problem)
            }
        }
    }
}
