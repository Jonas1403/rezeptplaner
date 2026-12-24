import Core
import CookMode
import Importer
import Planner
import SwiftData
import SwiftUI

/// Einzelne Screens für CI-Screenshots, wählbar über `-demoData -screen <name>`.
enum ScreenshotScreen: String {
    case detail, edit, cook
    case cookTimer = "cook-timer"
    case cookMachine = "cook-machine"
    case importStart = "import"
    case importPreview = "import-preview"
    case importError = "import-error"

    static var requested: ScreenshotScreen? {
        guard ProcessInfo.processInfo.arguments.contains("-demoData") else { return nil }
        return UserDefaults.standard.string(forKey: "screen").flatMap(ScreenshotScreen.init)
    }
}

struct ScreenshotHost: View {
    let screen: ScreenshotScreen
    @Query(sort: \Recipe.createdAt, order: .reverse) private var recipes: [Recipe]

    var body: some View {
        switch screen {
        case .detail:
            recipeScreen { recipe in
                RecipeDetailView(recipe: recipe) { recipe, servings in CookModeView(recipe: recipe, servings: servings) }
            }
        case .edit:
            recipeScreen { RecipeEditView(recipe: $0) }
        case .cook:
            recipeScreen { CookModeView(recipe: $0) }
        case .cookTimer:
            recipeScreen { CookModeView(recipe: $0, initialStep: 1) }
        case .cookMachine:
            recipeScreen { CookModeView(recipe: $0, initialStep: 2) }
        case .importStart:
            ImportView(pending: nil)
        case .importPreview:
            ImportView(pending: PendingImport(text: Self.sampleText))
        case .importError:
            ImportView(pending: PendingImport(url: URL(string: "https://www.instagram.com/p/beispiel/")))
        }
    }

    @ViewBuilder
    private func recipeScreen(@ViewBuilder content: (Recipe) -> some View) -> some View {
        if let recipe = recipes.first {
            NavigationStack { content(recipe) }
        }
    }

    private static let sampleText = """
    Schnelle Linsen-Bolognese 🍝
    Für 4 Portionen

    Zutaten:
    250 g rote Linsen
    1 Zwiebel
    2 EL Olivenöl
    1/2 TL Salz
    700 ml passierte Tomaten

    Zubereitung:
    1. Zwiebel würfeln und im Öl andünsten.
    2. Linsen und Tomaten zugeben und 20 Minuten köcheln lassen.
    3. Mit Salz abschmecken.

    #linsen #feierabendküche
    """
}
