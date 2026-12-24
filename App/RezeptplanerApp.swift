import Core
import CookMode
import Importer
import Planner
import SwiftData
import SwiftUI

@main
struct RezeptplanerApp: App {
    private let container: ModelContainer

    init() {
        let demo = ProcessInfo.processInfo.arguments.contains("-demoData")
        do {
            container = try ModelContainer(
                for: Recipe.self, PlannedMeal.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: demo)
            )
        } catch {
            fatalError("Datenspeicher konnte nicht geöffnet werden: \(error)")
        }
        if demo { DemoData.insert(into: container.mainContext) }
    }

    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(container)
    }
}

private enum AppTab: String {
    case recipes, week, shopping
}

private struct ImportRequest: Identifiable {
    let id = UUID()
    var pending: PendingImport?
}

private struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = AppTab(rawValue: UserDefaults.standard.string(forKey: "tab") ?? "") ?? .recipes
    @State private var importRequest: ImportRequest?

    var body: some View {
        TabView(selection: $tab) {
            Tab("Rezepte", systemImage: "book", value: AppTab.recipes) {
                RecipeLibraryView(onAddRecipe: { importRequest = ImportRequest() }) { recipe in
                    CookModeView(recipe: recipe)
                }
            }
            Tab("Woche", systemImage: "calendar", value: AppTab.week) { WeekPlanView() }
            Tab("Einkauf", systemImage: "cart", value: AppTab.shopping) { ShoppingListView() }
        }
        .sheet(item: $importRequest) { request in
            ImportView(pending: request.pending)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active, let pending = PendingImportStore.take() {
                importRequest = ImportRequest(pending: pending)
            }
        }
    }
}
