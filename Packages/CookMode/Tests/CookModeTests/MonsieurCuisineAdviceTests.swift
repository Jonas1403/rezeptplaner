import Core
import Testing
@testable import CookMode

private func advice(_ text: String, seconds: Int? = nil, thermo: ThermoStep? = nil) -> MonsieurCuisineAdvice? {
    MonsieurCuisineAdvice(step: RecipeStep(text: text, timerSeconds: seconds, thermo: thermo))
}

private let invalidThermo = ThermoStep(temperatureCelsius: 100, speed: 5, seconds: 300)

@Test(arguments: [
    ("Reis 15 Minuten kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Brokkoli 15 Minuten dampfgaren.", 900, "Programm Dampfgaren · 15 Min."),
    ("Bei 90 °C 10 Minuten köcheln lassen.", 600, "90 °C · 10 Min. · Stufe selbst wählen"),
    ("Bei 82 °C 10 Minuten köcheln lassen.", 600, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    ("Alles mit der Brühe 15 Minuten weich kochen.", 900, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Suppe pürieren.", 30, "Stufe 8 · 30 Sek."),
    ("Suppe pürieren.", 90, "Stufe 8 · 1:30 Min."),
    ("Suppe pürieren.", 65, "Stufe 8 · 1:05 Min."),
    ("Suppe pürieren.", nil, "Stufe 8"),
    ("Mehl mit Backpulver mischen.", nil, "Rühren: Stufe selbst wählen"),
    ("Kartoffeln kochen, dann pürieren.", nil, "Einzeln einstellen: Kochen, Pürieren"),
    ("Zwiebel hacken und dünsten.", nil, "Einzeln einstellen: Zerkleinern, Sanftes Garen"),
    ("Teig kneten und im Ofen backen.", nil, "Im Gerät nur: Kneten"),
    ("Das Steak scharf anbraten.", nil, "In der Pfanne braten"),
    ("Teigbällchen frittieren.", nil, "Nicht im Gerät frittieren"),
    ("Muskatnuss mahlen.", nil, "Nicht im Gerät zerkleinern"),
    ("Zucker auf 180 °C erhitzen.", nil, "Nicht im Gerät: über 130 °C nötig"),
    ("Reis kochen, nicht umrühren.", nil, "Im Topf garen: Das Messer rührt mit"),
    ("Nudeln nicht zu weich kochen.", nil, "Einstellung selbst wählen"),
] as [(String, Int?, String)])
func headlineSaysWhatToDo(text: String, seconds: Int?, headline: String) {
    #expect(advice(text, seconds: seconds)?.headline == headline)
}

@Test(arguments: [
    "Tomaten grob schneiden.", "Teig ruhen lassen.", "Im Ofen backen.", "Gemüse grillen.", "In der Mikrowelle erwärmen.",
    "Mit Salz abschmecken.", "Schokolade hacken.", "",
])
func noCardWithoutHelpfulContent(text: String) {
    #expect(advice(text) == nil)
}

@Test func recipeSettingsShowSpokenDurationAndReverse() throws {
    let thermo = ThermoStep(temperatureCelsius: 0, speed: 2, seconds: 90, reverse: true)
    let result = try #require(advice("Soße rühren.", thermo: thermo))
    #expect(result.headline == "ohne Temperatur · Stufe 2 · Linkslauf · 1:30 Min.")
    #expect(result.spokenHeadline == "ohne Temperatur, Stufe 2, Linkslauf, 1 Minute, 30 Sekunden")
    #expect(result.showsDisclaimer)
}

@Test func invalidRecipeSettingComesFirstAndKeepsTheRest() throws {
    let cooking = try #require(advice("Suppe kochen.", seconds: 300, thermo: invalidThermo))
    #expect(cooking.headline == "Einstellung im Rezept nicht übernehmen")
    #expect(cooking.recipeProblems.count == 1)
    #expect(cooking.suggestion?.origin == .manual)

    let frying = try #require(advice("Teig frittieren.", thermo: invalidThermo))
    #expect(frying.headline == "Einstellung im Rezept nicht übernehmen")
    #expect(frying.paragraphs == [Obstacle.deepFrying.reason])
}

@Test func invalidRecipeSettingShowsAnOtherwiseHiddenCard() throws {
    let result = try #require(advice("Teig ruhen lassen.", thermo: invalidThermo))
    #expect(result.recipeProblems.count == 1)
    #expect(result.paragraphs.isEmpty)
    #expect(result.suggestion == nil)
    #expect(result.showsDisclaimer)
}

@Test func blockedStepsNameAllReasonsAndWhatStillWorks() {
    let result = advice("Teig kneten, Teigbällchen frittieren, Nüsse in der Pfanne rösten.")
    #expect(result?.paragraphs == [Obstacle.deepFrying.reason, Obstacle.pan.reason, "Im Gerät möglich: Kneten."])
    #expect(result?.suggestion == nil)
    #expect(result?.showsDisclaimer == false)
}

/// Der Hinweis zu heißem Inhalt darf in keinem Fall fehlen, in dem gegart und püriert wird.
@Test(arguments: [
    "Kartoffeln kochen, dann pürieren.",
    "Ohne Deckel kochen, dann pürieren.",
    "Kürbis im Ofen backen und pürieren.",
    "Zwiebeln scharf anbraten, aufkochen und pürieren.",
    "Suppe pürieren.",
])
func hotPureeWarningIsNeverLost(text: String) {
    let result = advice(text)
    #expect(result?.notes.contains(ThermoAdvisor.hotPureeWarning.value) == true)
    #expect(result?.sources.contains(.connect(14)) == true)
}

@Test func hotPureeWarningAlsoAccompaniesRecipeSettings() {
    let result = advice("Suppe pürieren.", thermo: ThermoStep(speed: 8, seconds: 30))
    #expect(result?.suggestion?.origin == .recipe)
    #expect(result?.notes == [ThermoAdvisor.hotPureeWarning.value])
}
