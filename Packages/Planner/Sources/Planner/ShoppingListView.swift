import Core
import DesignSystem
import SwiftData
import SwiftUI

public struct ShoppingListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var meals: [PlannedMeal]
    @Query private var checks: [ShoppingCheck]
    @Query(sort: \ManualShoppingItem.createdAt) private var manualItems: [ManualShoppingItem]
    @State private var week = PlanWeek(containing: .now)
    @State private var newItemName = ""
    @State private var saveError: String?
    /// Zählt nur gesetzte Haken, löst die Haptik aus.
    @State private var checkCount = 0
    @State private var hold = PlacementHold()

    public init() {}

    public var body: some View {
        let records = checks.map { ShoppingCheckRecord($0) }
        let items = ShoppingListBuilder.items(
            for: meals.filter { week.contains($0.day) }.compactMap { MealRequirement($0) }
        )
        let checkedKeys = Set(items.filter { ShoppingChecks.isChecked($0, in: week, records: records) }.map(\.itemKey))
        let done = items.filter { hold.isDone($0.id, isChecked: checkedKeys.contains($0.itemKey)) }
        let open = items.filter { !hold.isDone($0.id, isChecked: checkedKeys.contains($0.itemKey)) }
        let doneManual = manualItems.filter { hold.isDone($0.id, isChecked: $0.isChecked) }
        let openManual = manualItems.filter { !hold.isDone($0.id, isChecked: $0.isChecked) }
        // Geteilt wird der gespeicherte Stand, nicht die kurz verzögerte Anzeige.
        let itemsToShare = items.filter { !checkedKeys.contains($0.itemKey) }
        let namesToShare = manualItems.filter { !$0.isChecked }.map(\.name)

        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Section {
                        WeekSwitcher(week: shownWeek)
                    }
                    plannedSection(open: open, checkedKeys: checkedKeys, hasItems: !items.isEmpty)
                    manualSection(openManual)
                    if !done.isEmpty || !doneManual.isEmpty {
                        doneSection(done, checkedKeys: checkedKeys, manual: doneManual)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .navigationTitle("Einkauf")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: ShoppingListText.make(week: week, items: itemsToShare, manualNames: namesToShare)) {
                            Label("Einkaufsliste teilen", systemImage: "square.and.arrow.up")
                        }
                        .disabled(itemsToShare.isEmpty && namesToShare.isEmpty)
                    }
                }
                .sensoryFeedback(.impact(weight: .light), trigger: checkCount)
                .saveErrorAlert($saveError)
                .task { deleteOutdatedChecks() }
                .task(id: hold.revision) { await releaseHeldRows() }
                .onDisappear { hold.releaseAll() }
                .task { await scrollToEndIfRequested(proxy) }
            }
        }
    }

    private func plannedSection(open: [ShoppingItem], checkedKeys: Set<String>, hasItems: Bool) -> some View {
        Section {
            if !hasItems {
                EmptyState(
                    "Noch keine Zutaten",
                    systemImage: "cart",
                    message: "Plane Gerichte für diese Woche, dann stehen die Zutaten hier."
                )
            } else if open.isEmpty {
                Label("Alle Zutaten sind abgehakt.", systemImage: "checkmark.circle")
                    .foregroundStyle(AppColor.secondaryText)
                    .frame(minHeight: TapTarget.minimum)
            }
            ForEach(open) { item in
                row(item, isChecked: checkedKeys.contains(item.itemKey))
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
                .foregroundStyle(AppColor.secondaryText)
        }
    }

    private func doneSection(_ items: [ShoppingItem], checkedKeys: Set<String>, manual: [ManualShoppingItem]) -> some View {
        Section {
            ForEach(items) { item in
                row(item, isChecked: checkedKeys.contains(item.itemKey))
            }
            ForEach(manual) { item in
                manualRow(item)
            }
            if !manual.isEmpty {
                Button(role: .destructive) {
                    save {
                        // Nicht `manual`: Dort steht kurz auch, was gerade wieder geöffnet wurde.
                        for item in manualItems where item.isAvailable && item.isChecked { modelContext.delete(item) }
                    }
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
            toggle(item.id, to: newValue) {
                // Frisch geladen: Beim Tipp auf eine noch ausblendende Zeile wäre `checks` veraltet.
                let existing = try modelContext.fetch(FetchDescriptor<ShoppingCheck>())
                ShoppingChecks.setChecked(newValue, item: item, in: week, existing: existing, context: modelContext)
            }
        }
    }

    private func manualRow(_ item: ManualShoppingItem) -> some View {
        ShoppingRow(name: item.name, amount: nil, origin: nil, isChecked: item.isChecked) { newValue in
            guard item.isAvailable else { return }
            toggle(item.id, to: newValue) { item.isChecked = newValue }
        }
        .swipeActions(edge: .trailing) {
            Button("Löschen", systemImage: "trash", role: .destructive) {
                guard item.isAvailable else { return }
                save { modelContext.delete(item) }
            }
        }
    }

    /// Speichert sofort, nur der Wechsel des Abschnitts wartet. Nach einem Speicherfehler gilt wieder der alte Stand.
    private func toggle(_ id: some Hashable, to isChecked: Bool, _ change: () throws -> Void) {
        if !reduceMotion { hold.hold(id, wasChecked: !isChecked) }
        if save(animated: false, change), isChecked { checkCount += 1 }
    }

    /// Jeder weitere Tipp bricht das Warten ab und beginnt es neu. So verrutscht die Liste nicht unter dem Finger.
    private func releaseHeldRows() async {
        guard !hold.isEmpty else { return }
        try? await Task.sleep(for: .milliseconds(500))
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : Motion.standard) { hold.releaseAll() }
    }

    /// Dieselbe Zutat kann in der anderen Woche einen anderen Stand haben.
    private var shownWeek: Binding<PlanWeek> {
        Binding(get: { week }, set: { newWeek in
            hold.releaseAll()
            week = newWeek
        })
    }

    private func addManualItem() {
        let name = newItemName.trimmed
        guard !name.isEmpty else { return }
        // Bei einem Fehler bleibt die Eingabe stehen.
        if save({ modelContext.insert(ManualShoppingItem(name: name)) }) { newItemName = "" }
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
        // Läuft beim Erscheinen, deshalb ohne Bewegung.
        save(animated: false) {
            ShoppingChecks.deleteOutdated(checks, currentWeek: currentWeek, context: modelContext)
        }
    }

    @discardableResult
    private func save(animated: Bool = true, _ change: () throws -> Void) -> Bool {
        do {
            // Ändern und Speichern in einem Zug, sonst wechselt ein neuer Eintrag mitten in der Bewegung seine ID.
            try withAnimation(animated && !reduceMotion ? Motion.standard : nil) {
                try change()
                try modelContext.saveOrRollback()
            }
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
