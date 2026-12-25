# Schnittstellen

Maßgeblich ist der Code in `Packages/Core/Sources/Core`. Änderungen nur durch den Lead.

## Modelle
- `Recipe` (SwiftData): Titel, Portionen, Zutaten `[Ingredient]`, Schritte `[RecipeStep]`, Quelle.
- `PlannedMeal` (SwiftData): Tag, Portionen, Rezept.
- `Ingredient`: Name, Menge, `IngredientUnit`.
- `RecipeStep`: Text, optionaler Timer, optionaler `ThermoStep`.
- `ThermoStep`: Temperatur, Stufe, Dauer, Linkslauf, Zubehör.
- `ShoppingCheck` (SwiftData): abgehakte Position der berechneten Liste (`itemKey`, `weekStart`, `amount`).
- `ManualShoppingItem` (SwiftData): von Hand ergänzte Position.
- `Recipe` und `RecipeDraft` haben ein optionales Bild (`imageData`). Löschen eines Rezepts löscht seine `PlannedMeal`.
- `Persistence.makeContainer(inMemory:)` erzeugt den Speicher, auch für Tests und Previews.
- `RecipeDraft`: Sendable-Zwischenformat zwischen Import und Persistenz.

## Import
`RecipeImporting.importRecipe(from: ImportSource) async throws -> RecipeDraft`

Die Share Extension schreibt ein `PendingImport` über `PendingImportStore` in die App-Group
`group.com.jonasknaup.rezeptplaner`. Mehrere warten in Reihenfolge, `save` meldet per `Bool`, ob es geklappt hat. Die App liest es beim Aktivwerden und öffnet `ImportView`.

## Küchentimer
Timer laufen als System-Timer über AlarmKit (`Packages/CookMode`), bei fehlender Erlaubnis ersatzweise als lokale Mitteilung.
`TimerWidget/` (Besitzer cookmode) zeigt sie auf dem Sperrbildschirm und in der Dynamic Island. Gemeinsamer Typ: `CookTimerMetadata` (Core).
`TimerWidget/TimerIntents.swift` gehört zu App und Widget. Mit `-demoData` laufen keine echten Alarme, außer mit `-systemTimers YES`.

## Öffentliche Einstiegs-Views (Signaturen stabil halten)
- `RecipeLibraryView(onAddRecipe:cookDestination:)` (Planner), `cookDestination` erhält Rezept und gewählte Portionen
- `WeekPlanView()`, `ShoppingListView()` (Planner)
- `RecipeDetailView(recipe:cookDestination:)`, `RecipeEditView(recipe:)` (Planner), beide ohne eigenen Aufruf
  durch andere Module, nur für die Bibliothek und Screenshots. Der Aufrufer stellt den `NavigationStack`.
- `ImportView(pending:)` (Importer)
- `CookModeView(recipe:servings:initialStep:)` (CookMode; `servings` ist optional und sonst `recipe.servings`, `initialStep` ist 0-basiert und optional), wird von der App in die Bibliothek hineingereicht

## Launch-Argumente für Screenshots
`-demoData` füllt Beispielrezepte in einen Speicher im RAM. `-tab recipes|week|shopping` wählt den Tab.
`-emptyStore` startet mit leerem Speicher im RAM. `-demoData -screen detail|edit|cook|cook-timer|cook-machine|import|import-preview|import-error|import-loading`
öffnet einen einzelnen Screen (`App/ScreenshotScreen.swift`). Weitere Zustände stellen `-demoImage`, `-demoManualItems`,
`-expandMonsieurCuisine YES`, `-screenshotTimer running|paused|finished`, `-showIngredientsSheet YES`, `-showCookingFinished YES`,
`-showPlanSheet YES`, `-showEditMealSheet YES` und `-scrollToEnd YES` her.
Neue Screens sollen über ein weiteres Argument erreichbar sein (Lead ergänzt `ci/screenshots.sh`).
