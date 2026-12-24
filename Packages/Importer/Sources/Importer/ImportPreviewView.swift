import Core
import DesignSystem
import SwiftData
import SwiftUI

/// Formular zum Korrigieren. Erst "Speichern" legt das Rezept an.
struct ImportPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Binding var draft: PreviewDraft
    @State private var editMode: EditMode = .inactive
    @State private var saveError: String?
    @State private var showsSaveError = false

    var body: some View {
        Form {
            if !visibleHints.isEmpty {
                Section {
                    ForEach(visibleHints, id: \.self) { ProblemText($0.message) }
                }
            }
            general
            ingredients
            steps
            if let host = draft.sourceURL?.host() {
                Section {
                    Label(host, systemImage: "link")
                        .frame(minHeight: TapTarget.minimum)
                } header: {
                    SectionTitle("Quelle")
                }
            }
        }
        .environment(\.editMode, $editMode)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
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
        .alert("Nicht gespeichert", isPresented: $showsSaveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    /// Den fehlenden Titel meldet bereits der Abschnitt selbst.
    private var visibleHints: [ImportHint] { draft.activeHints.filter { $0 != .missingTitle } }

    private var general: some View {
        Section {
            if let imageData = draft.imageData {
                RecipeImage(data: imageData)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .listRowInsets(EdgeInsets())
                Button(role: .destructive) {
                    draft.imageData = nil
                } label: {
                    Label("Bild entfernen", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                }
            }
            TextField("Titel", text: $draft.title, axis: .vertical)
                .frame(minHeight: TapTarget.minimum)
            ServingsStepper(servings: $draft.servings, in: 1...max(99, draft.servings))
        } header: {
            SectionTitle("Allgemein")
        } footer: {
            if draft.title.allSatisfy(\.isWhitespace) {
                ProblemText("Gib einen Titel ein, um zu speichern.")
            }
        }
    }

    private var ingredients: some View {
        Section {
            ForEach($draft.ingredients) { $field in
                IngredientEditRow(field: $field)
            }
            .onDelete { draft.ingredients.remove(atOffsets: $0) }
            .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
            addButton("Zutat hinzufügen") { draft.ingredients.append(PreviewDraft.IngredientField()) }
        } header: {
            SectionTitle("Zutaten")
        }
    }

    private var steps: some View {
        Section {
            ForEach($draft.steps) { $field in
                StepEditRow(field: $field)
            }
            .onDelete { draft.steps.remove(atOffsets: $0) }
            .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
            addButton("Schritt hinzufügen") { draft.steps.append(PreviewDraft.StepField()) }
        } header: {
            SectionTitle("Zubereitung")
        }
    }

    private func addButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    private func save() {
        modelContext.insert(Recipe(draft: draft.recipeDraft))
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = error.localizedDescription
            showsSaveError = true
        }
    }
}

struct SectionTitle: View {
    private let text: String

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

private struct ProblemText: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .foregroundStyle(AppColor.warning)
    }
}

private struct IngredientEditRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var field: PreviewDraft.IngredientField

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xSmall) {
            TextField("Zutat", text: $field.name, axis: .vertical)
                .frame(minHeight: TapTarget.minimum)
            quantityLayout {
                TextField("Menge", text: $field.amount.text)
                    .keyboardType(.decimalPad)
                    .frame(minHeight: TapTarget.minimum)
                Picker("Einheit", selection: $field.unit) {
                    Text("Ohne Einheit").tag(IngredientUnit?.none)
                    ForEach(IngredientUnit.allCases, id: \.self) { unit in
                        Text(unit.symbol).tag(IngredientUnit?.some(unit))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(minHeight: TapTarget.minimum)
            }
            if let problem = field.problem {
                ProblemText(problem)
            }
        }
    }

    private var quantityLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xSmall))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
    }
}

private struct StepEditRow: View {
    @Binding var field: PreviewDraft.StepField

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
                        .foregroundStyle(.secondary)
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
