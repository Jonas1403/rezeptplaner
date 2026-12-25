import Core
import CookMode
import Importer
import Planner
import SwiftData
import SwiftUI
import UIKit

/// Einzelne Screens für CI-Screenshots, wählbar über `-demoData -screen <name>`.
enum ScreenshotScreen: String {
    case detail, edit, cook
    case cookTimer = "cook-timer"
    case cookMachine = "cook-machine"
    case importStart = "import"
    case importPreview = "import-preview"
    case importError = "import-error"
    case importLoading = "import-loading"

    static var requested: ScreenshotScreen? {
        guard ProcessInfo.processInfo.arguments.contains("-demoData") else { return nil }
        return UserDefaults.standard.string(forKey: "screen").flatMap(ScreenshotScreen.init)
    }
}

enum ScreenshotData {
    /// Gezeichnetes Beispielbild, damit Karten und Detail auch mit Bild geprüft werden.
    @MainActor
    static func addImage(in context: ModelContext) {
        let newestFirst = FetchDescriptor<Recipe>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        guard let recipe = try? context.fetch(newestFirst).first else { return }
        let size = CGSize(width: 800, height: 600)
        recipe.imageData = UIGraphicsImageRenderer(size: size).image { renderer in
            UIColor(red: 0.86, green: 0.80, blue: 0.70, alpha: 1).setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            for (radius, color) in [(250.0, UIColor.white), (205, UIColor(red: 0.80, green: 0.22, blue: 0.12, alpha: 1))] {
                color.setFill()
                renderer.cgContext.fillEllipse(in: CGRect(x: 400 - radius, y: 300 - radius, width: radius * 2, height: radius * 2))
            }
        }.jpegData(compressionQuality: 0.8)
    }

    @MainActor
    static func addManualItems(in context: ModelContext) {
        context.insert(ManualShoppingItem(name: "Milch"))
        context.insert(ManualShoppingItem(name: "Backpapier", isChecked: true))
        // Schlüsselform siehe ShoppingItem.itemKey im Planner. Die Menge deckt jeden Bedarf der Demodaten.
        if let week = Calendar.current.dateInterval(of: .weekOfYear, for: .now) {
            context.insert(ShoppingCheck(itemKey: "tomate|mass", weekStart: week.start, amount: 10_000))
        }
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
        case .importLoading:
            // Reservierte Testadresse (RFC 5737), antwortet nie.
            ImportView(pending: PendingImport(url: URL(string: "https://192.0.2.1/rezept")))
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
