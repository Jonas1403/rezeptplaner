import Core
import Testing
@testable import CookMode

private func advice(_ text: String, seconds: Int? = nil, thermo: ThermoStep? = nil) -> MonsieurCuisineAdvice? {
    MonsieurCuisineAdvice(step: RecipeStep(text: text, timerSeconds: seconds, thermo: thermo))
}

private let invalidThermo = ThermoStep(temperatureCelsius: 100, speed: 5, seconds: 300)

let headlineCases: [(String, Int?, String)] = [
    ("Reis 15 Minuten kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Brokkoli 15 Minuten dampfgaren.", 900, "Programm Dampfgaren · 15 Min."),
    ("Bei 90 °C 10 Minuten köcheln lassen.", 600, "90 °C · 10 Min. · Stufe selbst wählen"),
    ("Bei 82 °C 10 Minuten köcheln lassen.", 600, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    ("Alles mit der Brühe 15 Minuten weich kochen.", 900, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Suppe 30 Sekunden pürieren.", 30, "Stufe 8 · 30 Sek."),
    ("Suppe 90 Sekunden pürieren.", 90, "Stufe 8 · 1:30 Min."),
    ("Suppe 65 Sek. pürieren.", 65, "Stufe 8 · 1:05 Min."),
    ("Suppe pürieren.", nil, "Stufe 8"),
    // Fremde Zeiten
    ("Die Suppe 5 Minuten abkühlen lassen und pürieren.", 300, "Stufe 8"),
    ("Brokkoli waschen, 5 Minuten abtropfen lassen und dampfgaren.", 300, "Programm Dampfgaren"),
    ("Linsen 30 Minuten einweichen, dann bei 95 °C garen.", 1800, "95 °C · Stufe selbst wählen"),
    ("Teig 5 Minuten ruhen lassen, dann 2 Minuten kneten.", 300, "Programm Kneten"),
    ("Bei 95 °C 1 Stunde und 15 Minuten garen.", 4500, "95 °C · 75 Min. · Stufe selbst wählen"),
    ("Bei 95 °C 1,5 Stunden garen.", 5400, "95 °C · 90 Min. · Stufe selbst wählen"),
    ("Bei 95 °C 15 Min. garen.", 900, "95 °C · 15 Min. · Stufe selbst wählen"),
    ("Bei 95 °C 10 bis 12 Minuten garen.", 600, "95 °C · 10 Min. · Stufe selbst wählen"),
    // Angaben aus dem Rezept, die nicht zum Belegten passen
    ("Fisch bei 80 °C 15 Minuten dampfgaren.", 900, "Dampfgaren: Temperatur selbst wählen"),
    ("Soße bei 80 °C 5 Minuten rühren.", 300, "80 °C · 5 Min. · Stufe selbst wählen"),
    ("Suppe bei 90 °C 1 Minute pürieren.", 60, "90 °C · 1 Min. · Stufe selbst wählen"),
    ("Hefeteig bei 37 °C 2 Minuten kneten.", 120, "37 °C · 2 Min. · Stufe selbst wählen"),
    ("Sahne bei 50 °C steif schlagen.", nil, "50 °C · Stufe selbst wählen"),
    ("Reis auf 80 °C kochen.", nil, "80 °C · Stufe selbst wählen"),
    ("Bei 95 °C, 30 Minuten garen.", 1800, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    ("Suppe auf Stufe 5 pürieren.", nil, "Pürieren: Stufe selbst wählen"),
    ("Fleisch auf 75 °C im Kern garen.", nil, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    // Nur belegte Zutaten
    ("Reis mit Milch 30 Minuten kochen.", 1800, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Reis-Pudding kochen.", nil, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Koche den Reis 15 Minuten.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Eier kochen, Reis kochen.", nil, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Butter auf 45 °C erwärmen und Nudeln kochen.", nil, "Einzeln einstellen: Sanftes Garen, Kochen"),
    ("Mehl mit Backpulver mischen.", nil, "Rühren: Stufe selbst wählen"),
    ("Kartoffeln kochen, dann pürieren.", nil, "Einzeln einstellen: Kochen, Pürieren"),
    ("Zwiebel hacken und dünsten.", nil, "Einzeln einstellen: Zerkleinern, Sanftes Garen"),
    ("Teig kneten und im Ofen backen.", nil, "Im Gerät nur: Kneten"),
    ("Das Steak scharf anbraten.", nil, "In der Pfanne zubereiten"),
    ("Teigbällchen frittieren.", nil, "Nicht im Gerät frittieren"),
    ("Muskatnuss mahlen.", nil, "Nicht im Gerät zerkleinern"),
    ("Zucker auf 180 °C erhitzen.", nil, "Nicht im Gerät: über 130 °C nötig"),
    ("Reis kochen, nicht umrühren.", nil, "Im Topf garen: Das Messer rührt mit"),
    ("Nudeln nicht zu weich kochen.", nil, "Einstellung selbst wählen"),
    // Temperaturen aus anderen Teilsätzen gelten nicht für kalte Arbeitsgänge
    ("Soße auf 60 °C abkühlen lassen und pürieren.", nil, "Stufe 8"),
    ("Hefe in 37 °C warmem Wasser auflösen, dann den Teig 2 Minuten kneten.", 120, "Programm Kneten · 2 Min."),
    ("Mehl mit 37 °C warmem Wasser 2 Minuten verkneten.", 120, "Kneten: Temperatur und Stufe selbst wählen"),
    // Wartezeiten sind nicht die Dauer
    ("Vor dem Pürieren 5 Minuten abkühlen lassen.", 300, "Stufe 8"),
    ("Nach 5 Minuten Abkühlzeit die Suppe pürieren.", 300, "Stufe 8"),
    ("Suppe pürieren (vorher 5 Minuten abkühlen lassen).", 300, "Stufe 8"),
    ("Suppe 5 Minuten abkühlen lassen – pürieren.", 300, "Stufe 8"),
    ("Den Teig nach 2 Minuten Ruhezeit kneten.", 120, "Programm Kneten"),
    ("Den 30 Minuten geruhten Teig kneten.", 1800, "Programm Kneten"),
    ("Vor dem Dampfgaren 10 Minuten marinieren.", 600, "Programm Dampfgaren"),
    ("Reis nach Belieben 15 Minuten kochen (nicht zu weich).", 900, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Reis (15 Minuten) kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Reis (mit Möhren) kochen.", nil, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Reis (mit Milch) kochen.", nil, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Bei 95 °C 10 – 12 Minuten garen.", 600, "95 °C · 10 Min. · Stufe selbst wählen"),
    // Stufe und Drehrichtung aus dem Rezept
    ("Zwiebeln 5 Sekunden auf Stufe 6 zerkleinern.", 5, "Stufe 6 · 5 Sek."),
    ("Möhren auf Stufe 6 zerkleinern.", nil, "Stufe 6"),
    ("Sahne auf Stufe 3 steif schlagen.", nil, "Stufe 3"),
    ("Sahne auf Stufe 4 steif schlagen.", nil, "Aufschlagen: Stufe selbst wählen"),
    ("Reis bei 100 °C auf Stufe 1 15 Minuten kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Suppe im Linkslauf pürieren.", nil, "Pürieren: Stufe selbst wählen"),
    // Aufsätze
    ("Gemüse in den Dampfgaraufsatz legen und 20 Minuten garen.", 1200, "Programm Dampfgaren · 20 Min."),
    ("Brokkoli in den Dampfgaraufsatz geben, 15 Minuten dampfgaren.", 900, "Programm Dampfgaren · 15 Min."),
    ("Gemüse in den Dampfgaraufsatz legen, Soße köcheln lassen.", nil, "Einzeln einstellen: Dampfgaren, Sanftes Garen"),
    ("Kartoffeln in den Kocheinsatz geben und 25 Minuten kochen.", 1500, "100 °C · Stufe 1 · 25 Min."),
    ("Kartoffeln im Kocheinsatz 25 Minuten garen.", 1500, "Stufe 1 · 25 Min. · Temperatur selbst wählen"),
    ("Gemüse im Kocheinsatz 15 Minuten dünsten.", 900, "Stufe 1 · 15 Min. · Temperatur selbst wählen"),
    ("Brokkoli im Kocheinsatz 15 Minuten dampfgaren.", 900, "Programm Dampfgaren · 15 Min."),
    // Der Ort endet bei der nächsten eigenen Zutat
    ("Auflauf backen. Soße 10 Minuten köcheln lassen.", 600, "Im Gerät nur: Sanftes Garen"),
    ("Blech mit Backpapier auslegen, Zwiebeln 5 Minuten andünsten.", 300, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    ("Während der Kuchen gebacken wird, Schokolade schmelzen.", nil, "Im Gerät nur: Sanftes Garen"),
    ("Butter in der Mikrowelle schmelzen, Zwiebeln andünsten.", nil, "Im Gerät nur: Sanftes Garen"),
    ("Öl in der Pfanne erhitzen, Zwiebeln andünsten.", nil, "In der Pfanne zubereiten"),
    // Übliche Formulierungen
    ("Den Reis zugedeckt 15 Minuten kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Reis waschen und 15 Minuten kochen.", 900, "100 °C · Stufe 1 · Linkslauf · 15 Min."),
    ("Rote Zwiebel hacken.", nil, "Stufe 6"),
    ("Zwiebel schälen und fein hacken.", nil, "Stufe 6"),
    ("Milch angießen und den Reis 15 Minuten kochen.", 900, "Kochen: Temperatur und Stufe selbst wählen"),
    ("Bei 80 bis 90 °C 10 Minuten garen.", 600, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
    ("Bei schwacher Hitze 1 1/2 Stunden köcheln lassen.", 5400, "Sanftes Garen: Temperatur und Stufe selbst wählen"),
]

@Test(arguments: headlineCases)
func headlineSaysWhatToDo(text: String, seconds: Int?, headline: String) {
    #expect(advice(text, seconds: seconds)?.headline == headline)
}

@Test(arguments: [
    "Tomaten grob schneiden.", "Teig ruhen lassen.", "Im Ofen backen.", "Gemüse grillen.", "In der Mikrowelle erwärmen.",
    "Mit Salz abschmecken.", "Schokolade hacken.", "",
    "In den Ofen schieben und 30 Minuten garen.", "In den Ofen schieben. 30 Minuten garen.", "Topf in den Ofen stellen und 30 Minuten garen.",
    "Auf das Blech legen und 30 Minuten garen.", "Fleisch in den Ofen schieben, Gemüse dazugeben und garen.", "Auf den Grill legen und 10 Minuten garen.",
    "Mit knusprig gerösteten Croûtons servieren.", "Knusprig servieren.", "Pfanne vom Herd nehmen.",
    "Soße in die Pfanne geben und servieren.",
    "Zwiebel mit Paprika hacken.", "Zwiebeln mit Walnüssen mahlen.", "Fleisch ohne Knochen zerkleinern.",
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
    "Alles 20 Minuten kochen und gut durchmixen.",
    "Alles aufkochen und mit dem Stabmixer cremig aufmixen.",
    "Kartoffeln kochen und mit dem Pürierstab glatt rühren.",
    "Suppe aufkochen und im Mixer fein zerkleinern.",
    "Gemüse garen und zerkleinern.",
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

@Test func choppingBeforeCookingNeedsNoHeatWarning() {
    #expect(advice("Zwiebel hacken und dünsten.")?.notes.isEmpty == true)
}

@Test func deviationFromTheManualIsNamed() {
    let result = advice("Fisch bei 80 °C 15 Minuten dampfgaren.", seconds: 900)
    #expect(result?.suggestion?.openPoints.map(\.text) == ["Temperatur: Im Rezept steht 80 °C, belegt ist für diesen Arbeitsgang nur 120 °C."])
}

@Test(arguments: [
    ("Bei 80 bis 90 °C 10 Minuten garen.", 600, "Temperatur: Im Rezept steht 80 bis 90 °C."),
    ("Bei 80 °C – 90 °C garen.", nil, "Temperatur: Im Rezept steht 80 bis 90 °C."),
    ("Bei schwacher Hitze 1 1/2 Stunden köcheln lassen.", nil, "Dauer: Die Zeit im Schritt lässt sich diesem Arbeitsgang nicht sicher zuordnen."),
    ("Den 30 Minuten geruhten Teig kneten.", 1800, "Dauer: Die Zeit im Schritt lässt sich diesem Arbeitsgang nicht sicher zuordnen."),
    ("Suppe pürieren.", nil, "Dauer: steht nicht im Rezept."),
    ("Gemüse im Kocheinsatz dünsten.", nil, "Temperatur: Die Anleitung nennt 100 °C nur als Beispiel zum Kochen."),
    ("Sahne auf Stufe 4 steif schlagen.", nil, "Stufe: Im Rezept steht Stufe 4, die App kennt als Herstellerangabe Stufe 3."),
    ("Zwiebeln auf Stufe 6 im Linkslauf zerkleinern.", nil, "Stufe: für diesen Arbeitsgang im Linkslauf nicht belegt."),
    ("Suppe im Linkslauf pürieren.", nil, "Drehrichtung: Im Rezept steht Linkslauf, er geht nur bis Stufe 3."),
    ("Mehl mit 37 °C warmem Wasser verkneten.", nil, "Temperatur: Im Rezept steht 37 °C, das beschreibt womöglich nur die Zutat."),
] as [(String, Int?, String)])
func openPointsSayWhatIsInTheRecipe(text: String, seconds: Int?, point: String) {
    #expect(advice(text, seconds: seconds)?.suggestion?.openPoints.map(\.text).contains(point) == true)
}

@Test func steamingInTheBasketNeedsLessWater() {
    let result = advice("Brokkoli im Kocheinsatz dampfgaren.")
    #expect(result?.suggestion?.attachment == "Kocheinsatz")
    #expect(result?.notes.first?.hasPrefix("500 ml Wasser") == true)
}
