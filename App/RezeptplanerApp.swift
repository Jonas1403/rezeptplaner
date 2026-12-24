import Core
import CookMode
import DesignSystem
import Importer
import Planner
import SwiftData
import SwiftUI
import UserNotifications

@main
struct RezeptplanerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let demo = arguments.contains("-demoData")
        let empty = arguments.contains("-emptyStore")
        do {
            container = try Persistence.makeContainer(inMemory: demo || empty)
        } catch {
            fatalError("Datenspeicher konnte nicht geöffnet werden: \(error)")
        }
        UNUserNotificationCenter.current().delegate = ForegroundNotifications.shared
        if demo { DemoData.insert(into: container.mainContext) }
        if arguments.contains("-demoImage") { ScreenshotData.addImage(in: container.mainContext) }
        if arguments.contains("-demoManualItems") { ScreenshotData.addManualItems(in: container.mainContext) }
        // Sonst wechseln die IDs beim ersten automatischen Speichern, während schon Views darauf verweisen.
        if demo { try? container.mainContext.save() }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let screen = ScreenshotScreen.requested {
                    ScreenshotHost(screen: screen)
                } else {
                    RootView()
                }
            }
            .tint(AppColor.accent)
            // Timer können inzwischen auf dem Sperrbildschirm pausiert, beendet oder abgelaufen sein.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { Task { await CookTimers.refresh() } }
            }
        }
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
                RecipeLibraryView(onAddRecipe: { importRequest = ImportRequest() }) { recipe, servings in
                    CookModeView(recipe: recipe, servings: servings)
                }
            }
            Tab("Woche", systemImage: "calendar", value: AppTab.week) { WeekPlanView() }
            Tab("Einkauf", systemImage: "cart", value: AppTab.shopping) { ShoppingListView() }
        }
        .sheet(item: $importRequest, onDismiss: openPendingImport) { request in
            ImportView(pending: request.pending)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { openPendingImport() }
        }
    }

    /// Ein offener Import wird nicht verdrängt, der neue folgt nach dem Schließen.
    private func openPendingImport() {
        guard importRequest == nil, let pending = PendingImportStore.take() else { return }
        importRequest = ImportRequest(pending: pending)
    }
}
