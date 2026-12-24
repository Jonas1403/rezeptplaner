import Core
import Foundation
import Testing
@testable import CookMode

private let suitableSteps: [(String, MachineOperation)] = [
    ("Alles mit der Brühe 15 Minuten weich kochen.", .cook),
    ("Koche die Nudeln in Salzwasser und gieße sie ab.", .cook),
    ("Die Suppe fein pürieren und mit Salz abschmecken.", .puree),
    ("12 Minuten sanft köcheln lassen und dabei gelegentlich umrühren.", .gentleHeat),
    ("Aufkochen und 10 Minuten köcheln lassen.", .gentleHeat),
    ("Milch erwärmen, aber nicht kochen.", .gentleHeat),
    ("Zwiebel fein hacken.", .chop),
    ("Brokkoli 15 Minuten dampfgaren.", .steam),
    ("Mehl und Wasser zu einem Teig verkneten.", .knead),
    ("Sahne steif schlagen.", .whip),
    ("Hackfleisch leicht anbraten.", .sear),
    ("Brate die Zwiebeln kurz an.", .sear),
    ("Mehl mit Backpulver mischen.", .stir),
]

@Test(arguments: suitableSteps)
func recognizesSuitableSteps(text: String, operation: MachineOperation) {
    let result = StepSuitability.assess(text)
    #expect(result.verdict == .suitable, "\(text): \(result.reason)")
    #expect(result.operation == operation)
}

@Test(arguments: [
    "Ofen auf 200 °C Ober-/Unterhitze vorheizen.",
    "Auf einem Blech 35 Minuten backen.",
    "Zwiebeln in der Pfanne dünsten.",
    "Das Steak scharf anbraten.",
    "Fleisch von beiden Seiten braten.",
    "Gemüse 10 Minuten grillen.",
    "Teigbällchen frittieren.",
    "Zucker auf 180 °C erhitzen.",
    "Muskatnuss mahlen.",
    "Teig im Kühlschrank ruhen lassen.",
    "Teig mit den Händen kneten.",
    "Spinat unterheben und zusammenfallen lassen.",
])
func rejectsUnsuitableSteps(text: String) {
    let result = StepSuitability.assess(text)
    #expect(result.verdict == .unsuitable, "\(text): \(result.reason)")
    #expect(result.operation == nil)
}

@Test(arguments: [
    // Gemischte Schritte
    "Teig kneten und im Ofen backen.",
    "Zwiebel fein hacken und im Öl 5 Minuten glasig dünsten.",
    "Kartoffeln kochen, dann pürieren.",
    "Gemüse in Stücke schneiden und mit dem Öl mischen.",
    // Verneinungen
    "Nicht im Ofen, sondern im Topf kochen.",
    "Nudeln nicht zu weich kochen.",
    "Ohne Deckel 10 Minuten köcheln lassen.",
    "Reis 15 Minuten kochen, nicht umrühren.",
    "Nicht pürieren.",
    // Schneiden und kein erkennbarer Arbeitsgang
    "Tomaten grob schneiden.",
    "Mit Salz und Pfeffer abschmecken.",
    "",
])
func staysUnclearWhenInDoubt(text: String) {
    let result = StepSuitability.assess(text)
    #expect(result.verdict == .unclear, "\(text): \(result.reason)")
    #expect(result.operation == nil)
}

@Test(arguments: [
    "Gekochte Kartoffeln und gebackene Zwiebeln zugeben.",
    "Backpulver und Kochsahne bereitstellen.",
])
func adjectivesAndNounsAreNoOperations(text: String) {
    #expect(StepSuitability.assess(text).verdict == .unclear)
}

@Test func decomposedUmlautsAreRecognized() {
    let text = "Suppe pürieren.".decomposedStringWithCanonicalMapping
    #expect(StepSuitability.assess(text).operation == .puree)
}

@Test func readsTemperatures() {
    #expect(StepSuitability.temperatures(in: "auf 80 °C erhitzen") == [80])
    #expect(StepSuitability.temperatures(in: "auf 80 bis 90 Grad erhitzen") == [80, 90])
    #expect(StepSuitability.temperatures(in: "10 Minuten kochen").isEmpty)
}

@Test func unsuitableAndUnclearStepsGetNoSuggestion() {
    let thermo = ThermoStep(temperatureCelsius: 100, speed: 1, seconds: 60)
    for text in ["Im Ofen 30 Minuten backen.", "Kartoffeln kochen, dann pürieren."] {
        let step = RecipeStep(text: text, timerSeconds: 60, thermo: thermo)
        #expect(ThermoAdvisor.advice(for: step).suggestion == nil)
    }
}
