import Core
import DesignSystem
import SwiftData
import SwiftUI

public struct ShoppingListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var meals: [PlannedMeal]
    @Query private var checks: [ShoppingCheck]
    @Query(sort: \ManualShoppingItem.createdAt) private var manualItems: [ManualShoppingItem]
    @State private var week = PlanWeek(containing: .now)
    @State private var newItemName = ""
    @State private var saveError: String?

    public init() {}

    public var body: some View {
        let records = checks.map { ShoppingCheckRecord($0) }
        let items = ShoppingListBuilder.items(
            for: meals.filter { week.contains($0.day) }.compactMap { MealRequirement($0) }
        )
        let open = items.filter { !ShoppingChecks.isChecked($0, in: week, records: records) }
        let done = items.filter { ShoppingChecks.isChecked($0, in: week, records: records) }
        let openManual = manualItems.filter { !$0.isChecked }
        let doneManual = manualItems.filter(\.isChecked)

        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Section {
                        WeekSwitcher(week: $week)
                    }
                    plannedSection(open: open, hasItems: !items.isEmpty)
                    manualSection(openManual)
                    if !done.isEmpty || !doneManual.isEmpty {
                        doneSection(done, manual: doneManual)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .navigationTitle("Einkauf")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: ShoppingListText.make(week: week, items: open, manualNames: openManual.map(\.name))) {
                            Label("Einkaufsliste teilen", systemImage: "square.and.arrow.up")
                        }
                        .disabled(open.isEmpty && openManual.isEmpty)
                    }
                }
                .saveErrorAlert($saveError)
                .task { deleteOutdatedChecks() }
                .task { await scrollToEndIfRequested(proxy) }
            }
        }
    }

    private func plannedSection(open: [ShoppingItem], hasItems: Bool) -> some View {
        Section {
            if !hasItems {
                EmptyState(
                    "Noch keine Zutaten",
                    systemImage: "cart",
                    message: "Plane Gerichte für diese Woche, dann stehen die Zutaten hier."
                )
            } else if open.isEmpty {
                Label("Alle Zutaten sind abgehakt.", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(minHeight: TapTarget.minimum)
            }
            ForEach(open) { item in
                row(item, isChecked: false)
            }
        } header: {
            SectionTitle("Aus dem Wochenplan")
        }
    }

    private func manualSection(_ items: [ManualShoppingItem]) -> some View {
        Section {
            ForEach(items) { item in
                manualRow(item)
            }
            HStack(spacing: Spacing.medium) {
                TextField("Eigener Eintrag", text: $newItemName)
                    .submitLabel(.done)
                    .onSubmit(addManualItem)
                    .frame(minHeight: TapTarget.minimum)
                Button(action: addManualItem) {
                    Label("Eintrag hinzufügen", systemImage: "plus.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(minWidth: TapTarget.minimum, minHeight: TapTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(newItemName.trimmed.isEmpty)
            }
        } header: {
            SectionTitle("Eigene Einträge")
        } footer: {
            Text("Eigene Einträge erscheinen in jeder Woche, bis du sie löschst.")
        }
    }

    private func doneSection(_ items: [ShoppingItem], manual: [ManualShoppingItem]) -> some View {
        Section {
            ForEach(items) { item in
                row(item, isChecked: true)
            }
            ForEach(manual) { item in
                manualRow(item)
            }
            if !manual.isEmpty {
                Button(role: .destructive) {
                    manual.forEach { modelContext.delete($0) }
                    save()
                } label: {
                    Text("Erledigte eigene Einträge löschen")
                        .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                }
                .id(Self.endID)
            }
        } header: {
            SectionTitle("Erledigt")
        }
    }

    private func row(_ item: ShoppingItem, isChecked: Bool) -> some View {
        ShoppingRow(
            name: item.name,
            amount: item.quantityText,
            origin: item.recipeTitles.joined(separator: ", "),
            isChecked: isChecked
        ) { newValue in
            ShoppingChecks.setChecked(newValue, item: item, in: week, existing: checks, context: modelContext)
            save()
        }
    }

    private func manualRow(_ item: ManualShoppingItem) -> some View {
        ShoppingRow(name: item.name, amount: nil, origin: nil, isChecked: item.isChecked) { newValue in
            item.isChecked = newValue
            save()
        }
        .swipeActions(edge: .trailing) {
            Button("Löschen", systemImage: "trash", role: .destructive) {
                modelContext.delete(item)
                save()
            }
        }
    }

    private func addManualItem() {
        let name = newItemName.trimmed
        guard !name.isEmpty else { return }
        modelContext.insert(ManualShoppingItem(name: name))
        // Bei einem Fehler bleibt die Eingabe stehen.
        if save() { newItemName = "" }
    }

    private static let endID = "Listenende"

    /// `-scrollToEnd YES` zeigt das Listenende, nur für CI-Screenshots.
    /// Mehrere Anläufe, weil die Liste Zeilenhöhen außerhalb des Bildschirms zunächst schätzt.
    private func scrollToEndIfRequested(_ proxy: ScrollViewProxy) async {
        guard UserDefaults.standard.bool(forKey: "scrollToEnd") else { return }
        for _ in 0..<3 {
            try? await Task.sleep(for: .milliseconds(400))
            proxy.scrollTo(Self.endID, anchor: .bottom)
        }
    }

    private func deleteOutdatedChecks() {
        let currentWeek = PlanWeek(containing: .now)
        let hasOutdated = checks.contains {
            ShoppingChecks.isOutdated(ShoppingCheckRecord($0), currentWeek: currentWeek)
        }
        guard hasOutdated else { return }
        ShoppingChecks.deleteOutdated(checks, currentWeek: currentWeek, context: modelContext)
        save()
    }

    @discardableResult
    private func save() -> Bool {
        do {
            try modelContext.saveOrRollback()
            return true
        } catch {
            saveError = error.localizedDescription
            return false
        }
    }
}

private struct ShoppingRow: View {
    let name: String
    let amount: String?
    let origin: String?
    let isChecked: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        IngredientRow(name: name, amount: amount, detail: origin, isChecked: binding)
    }

    private var binding: Binding<Bool> {
        Binding(get: { isChecked }, set: { onChange($0) })
    }
}

enum ShoppingListText {
    /// Nur offene Positionen, eine je Zeile.
    static func make(week: PlanWeek, items: [ShoppingItem], manualNames: [String]) -> String {
        let planned = items.map { item in
            [item.quantityText, item.name].compactMap { $0 }.joined(separator: " ")
        }
        let lines = (planned + manualNames).map { "- " + $0 }
        return (["Einkaufsliste " + week.rangeText] + lines).joined(separator: "\n")
    }
}
