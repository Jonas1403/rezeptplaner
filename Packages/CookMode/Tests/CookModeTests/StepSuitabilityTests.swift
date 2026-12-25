import Core
import Foundation
import Testing
@testable import CookMode

let suitableSteps: [(String, MachineOperation)] = [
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
    #expect(result.verdict == .single(operation), "\(text)")
    #expect(result.operation == operation)
}

let otherSteps: [(String, StepSuitability.Verdict)] = [
    // Gehört nicht ins Gerät
    ("Zwiebeln in der Pfanne dünsten.", .blocked(.pan)),
    ("Das Steak scharf anbraten.", .blocked(.pan)),
    ("Fleisch von beiden Seiten braten.", .blocked(.pan)),
    ("Nüsse in der Pfanne ohne Fett rösten.", .blocked(.pan)),
    ("Teigbällchen frittieren.", .blocked(.deepFrying)),
    ("Zucker auf 180 °C erhitzen.", .blocked(.tooHot)),
    ("Muskatnuss mahlen.", .blocked(.tooHard)),
    ("Reis 15 Minuten kochen, nicht umrühren.", .blocked(.constantStirring)),
    ("Reis kochen, das Umrühren vermeiden.", .blocked(.constantStirring)),
    ("Hähnchen von allen Seiten kräftig anbraten.", .blocked(.pan)),
    ("Zwiebeln in die Pfanne geben und 5 Minuten dünsten.", .blocked(.pan)),
    ("Krapfen in heißem Öl schwimmend backen.", .blocked(.deepFrying)),
    // Ohne Gerät
    ("In den Ofen schieben und bei 180 °C 30 Minuten garen.", .irrelevant),
    ("Ofen auf 200 °C Ober-/Unterhitze vorheizen.", .irrelevant),
    ("Auf einem Blech 35 Minuten backen.", .irrelevant),
    ("Im Ofen bei 200 °C backen, bis alles goldbraun ist.", .irrelevant),
    ("In den Ofen schieben, bei 200 °C fertig backen.", .irrelevant),
    ("Gemüse 10 Minuten grillen.", .irrelevant),
    ("Teig im Kühlschrank ruhen lassen.", .irrelevant),
    ("Teig mit den Händen kneten.", .irrelevant),
    ("Spinat unterheben und zusammenfallen lassen.", .irrelevant),
    ("Tomaten grob schneiden.", .irrelevant),
    ("Mit Salz und Pfeffer abschmecken.", .irrelevant),
    ("Nicht pürieren.", .irrelevant),
    ("", .irrelevant),
    // Gemischt
    ("Teig kneten und im Ofen backen.", .partly(.knead)),
    ("Gemüse in Stücke schneiden und mit dem Öl mischen.", .partly(.stir)),
    ("Zwiebel fein hacken und im Öl 5 Minuten glasig dünsten.", .separate([.chop, .gentleHeat])),
    ("Kartoffeln kochen, dann pürieren.", .separate([.cook, .puree])),
    // Verneinungen
    ("Nudeln nicht zu weich kochen.", .negated),
    ("Ohne Deckel 10 Minuten köcheln lassen.", .negated),
    ("Nicht im Ofen, sondern im Topf kochen.", .single(.cook)),
    ("Kartoffeln mit Brühe statt Wasser kochen.", .single(.cook)),
    ("In den Ofen schieben, Soße im Topf köcheln.", .partly(.gentleHeat)),
    ("Zwiebeln andünsten, nicht braten.", .single(.gentleHeat)),
    // Adjektive und Nomen sind keine Arbeitsgänge
    ("Gekochte Kartoffeln und gebackene Zwiebeln zugeben.", .irrelevant),
    ("Backpulver und Kochsahne bereitstellen.", .irrelevant),
]

@Test(arguments: otherSteps)
func sortsStepsByRule(text: String, verdict: StepSuitability.Verdict) {
    #expect(StepSuitability.assess(text).verdict == verdict, "\(text)")
}

@Test(arguments: [
    ("Muskatnuss mahlen, Nudeln nicht zu weich kochen.", Obstacle.tooHard),
    ("Zwiebeln in der Pfanne braten, dann frittieren.", .deepFrying),
    ("Fleisch scharf anbraten, im Ofen garen.", .pan),
    ("Ofen vorheizen. Zucker auf 180 °C erhitzen.", .tooHot),
])
func mostImportantObstacleWins(text: String, obstacle: Obstacle) {
    #expect(StepSuitability.assess(text).verdict == .blocked(obstacle), "\(text)")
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

@Test func readsDurations() {
    #expect(StepSuitability.durations(in: "10-12 Minuten") == [600])
    #expect(StepSuitability.durations(in: "1 Stunde und 30 Minuten") == [5400])
    #expect(StepSuitability.durations(in: "eine halbe Stunde") == [1800])
    #expect(StepSuitability.durations(in: "fünf Minuten") == [300])
    #expect(StepSuitability.durations(in: "1/2 Stunde") == [1800])
    #expect(StepSuitability.durations(in: "1 1/2 Stunden") == [5400])
    #expect(StepSuitability.durations(in: "1½ Stunden") == [5400])
}

@Test func onlySingleOperationsGetASuggestion() {
    let thermo = ThermoStep(temperatureCelsius: 100, speed: 1, seconds: 60)
    for text in ["Im Ofen 30 Minuten backen.", "Kartoffeln kochen, dann pürieren."] {
        let step = RecipeStep(text: text, timerSeconds: 60, thermo: thermo)
        #expect(ThermoAdvisor.advice(for: step).suggestion == nil)
    }
}
