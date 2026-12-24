import Core
import Foundation

/// Vorschlag für die Geräteeinstellung. `nil` heißt immer: nicht belegt oder nicht im Rezept, siehe `openPoints`.
struct ThermoSuggestion: Sendable, Equatable {
    enum Origin: Sendable, Equatable {
        /// Einstellung stand im Rezept und liegt innerhalb der belegten Grenzen.
        case recipe
        /// Aus den Herstellerangaben abgeleitet.
        case manual
    }

    var origin: Origin
    var temperatureCelsius: Int?
    var speed: Int?
    var seconds: Int?
    var reverse: Bool?
    var attachment: String?
    /// Automatikprogramm am Gerät, falls es eines für alle Modelle gibt.
    var program: String?
    /// Was sich nicht belegen lässt und am Gerät selbst zu wählen ist.
    var openPoints: [String] = []
    var notes: [String] = []
    var sources: [ManualSource] = []

    /// Vollständige Einstellung, nur wenn nichts offen ist.
    var thermoStep: ThermoStep? {
        guard openPoints.isEmpty, let seconds, let reverse else { return nil }
        return ThermoStep(
            temperatureCelsius: temperatureCelsius,
            speed: speed.map(Double.init),
            seconds: seconds,
            reverse: reverse,
            attachment: attachment
        )
    }
}

struct ThermoAdvice: Sendable, Equatable {
    let suitability: StepSuitability
    /// Nur bei geeigneten Schritten.
    let suggestion: ThermoSuggestion?
    /// Warum die Einstellung aus dem Rezept verworfen wurde.
    let recipeProblems: [String]
}

enum ThermoAdvisor {
    private typealias Limits = MonsieurCuisineLimits

    static func advice(for step: RecipeStep) -> ThermoAdvice {
        let suitability = StepSuitability.assess(step.text)
        let problems = step.thermo.map(Limits.violations(in:)) ?? []
        guard suitability.verdict == .suitable, let operation = suitability.operation else {
            return ThermoAdvice(suitability: suitability, suggestion: nil, recipeProblems: problems)
        }
        // Eine reine Zeitangabe ist noch keine Geräteeinstellung.
        if let thermo = step.thermo, problems.isEmpty, thermo.temperatureCelsius != nil || thermo.speed != nil {
            return ThermoAdvice(suitability: suitability, suggestion: fromRecipe(thermo), recipeProblems: [])
        }
        let suggestion = fromManual(operation, suitability: suitability, seconds: step.timerSeconds)
        return ThermoAdvice(suitability: suitability, suggestion: suggestion, recipeProblems: problems)
    }

    private static func fromRecipe(_ thermo: ThermoStep) -> ThermoSuggestion {
        ThermoSuggestion(
            origin: .recipe,
            temperatureCelsius: thermo.temperatureCelsius,
            speed: thermo.speed.map { Int($0) },
            seconds: thermo.seconds,
            reverse: thermo.reverse,
            attachment: thermo.attachment
        )
    }

    private static func fromManual(_ operation: MachineOperation, suitability: StepSuitability, seconds: Int?) -> ThermoSuggestion {
        var result = ThermoSuggestion(origin: .manual)
        var maxSeconds = Limits.maxSeconds.value

        switch operation {
        case .cook:
            applyTemperature(from: suitability.clause, fallback: Limits.boilingTemperature, to: &result)
            result.speed = Limits.boilingSpeed.value
            result.sources += Limits.boilingSpeed.sources
            applyReverse(to: &result)
            result.notes.append("Gilt für Kochen in Flüssigkeit. Höchstens \(liters(Limits.maxFillLiters.value)) insgesamt einfüllen.")
            result.sources += Limits.maxFillLiters.sources

        case .gentleHeat:
            applyTemperature(from: suitability.clause, fallback: nil, to: &result)
            result.openPoints.append("Stufe: nicht belegt, mit Temperatur höchstens Stufe \(Limits.maxSpeedWithHeat.value).")
            result.sources += Limits.maxSpeedWithHeat.sources
            applyReverse(to: &result)

        case .sear:
            applyTemperature(from: suitability.clause, fallback: Limits.searTemperature, to: &result)
            result.speed = Limits.searSpeed.value
            result.program = "Anbraten"
            maxSeconds = Limits.searMaxSeconds.value
            result.notes.append("Nur leichtes Anbraten, höchstens \(Limits.searMaxGrams.value) g. Die Drehrichtung steuert das Programm.")
            result.sources += Limits.searMaxGrams.sources + Limits.searMaxSeconds.sources

        case .steam:
            result.temperatureCelsius = Limits.steamTemperature.value
            result.program = "Dampfgaren"
            result.attachment = "Dampfgaraufsatz"
            maxSeconds = Limits.steamMaxSeconds.value
            result.notes.append("\(Limits.steamWaterLiters.value) Liter Wasser in den Mixbehälter füllen. Die Stufe gibt das Programm vor.")
            result.sources += Limits.steamTemperature.sources + Limits.steamWaterLiters.sources

        case .knead:
            result.speed = Limits.kneadSpeed.value
            result.program = "Kneten"
            maxSeconds = Limits.kneadMaxSeconds.value
            result.notes.append("Höchstens \(Limits.kneadMaxFlourGrams.value) g Mehl. Die Drehrichtung steuert das Programm.")
            result.sources += Limits.kneadSpeed.sources + Limits.kneadMaxSeconds.sources

        case .puree:
            result.speed = Limits.pureeSpeed.value
            result.reverse = false
            maxSeconds = Limits.maxSeconds(forSpeed: Double(Limits.pureeSpeed.value))
            // connect SKMC 1200 A1, S. 16 (Temperatur auf 0) und S. 14 (10 Sekunden warten).
            result.notes.append("Nach dem Kochen zuerst die Temperatur auf 0 stellen. Nach dem Pürieren etwa 10 Sekunden warten, dann den Deckel öffnen.")
            result.sources += Limits.pureeSpeed.sources + Limits.maxSecondsFast.sources + [.connect(14)]

        case .chop:
            result.reverse = false
            let settings = suitability.isFirstClause
                ? Limits.chopping.value.filter { suitability.clause.matches("\\b(?:\($0.pattern))\\b") }
                : []
            if settings.count == 1 {
                result.speed = settings[0].speed
                result.notes.append("Herstellerangabe für \(settings[0].hint).")
                result.sources += Limits.chopping.sources
                maxSeconds = Limits.maxSeconds(forSpeed: Double(settings[0].speed))
            } else {
                result.openPoints.append("Stufe: für diese Zutaten nicht eindeutig belegt.")
            }

        case .whip:
            result.attachment = "Rühraufsatz"
            if suitability.clause.matches("\\b(?:sahne|schlagsahne)\\b") {
                result.speed = Limits.creamSpeed.value
                result.sources += Limits.creamSpeed.sources
            } else {
                result.openPoints.append("Stufe: nicht belegt, mit Rühraufsatz höchstens Stufe \(Limits.maxSpeedWhisk.value).")
            }
            result.openPoints.append("Drehrichtung: in der Anleitung nicht genannt.")
            result.notes.append("Mindestens \(Limits.creamMinGrams.value) g Sahne oder \(Limits.eggWhiteMinCount.value) Eiweiß. Turbo nicht verwenden.")
            result.sources += Limits.maxSpeedWhisk.sources + Limits.creamMinGrams.sources

        case .stir:
            result.openPoints.append("Stufe: nicht belegt, im Linkslauf höchstens Stufe \(Limits.maxSpeedReverse.value).")
            applyReverse(to: &result)
        }

        applyDuration(seconds, limit: maxSeconds, to: &result)
        result.sources = result.sources.reduce(into: []) { unique, source in
            if !unique.contains(source) { unique.append(source) }
        }
        return result
    }

    /// Linkslauf „dient dem schonenden Rühren von Lebensmitteln, die nicht zerkleinert werden sollen“.
    private static func applyReverse(to result: inout ThermoSuggestion) {
        result.reverse = true
        result.sources += Limits.maxSpeedReverse.sources
    }

    /// Eine eindeutige Temperatur aus dem Rezept geht vor, sonst gilt die Herstellerangabe.
    private static func applyTemperature(from clause: String, fallback: Sourced<Int>?, to result: inout ThermoSuggestion) {
        let stated = clause.matches("kerntemperatur") ? [] : StepSuitability.temperatures(in: clause)
        if stated.count == 1 {
            if Limits.temperatures.value.contains(stated[0]) {
                result.temperatureCelsius = stated[0]
                result.sources += Limits.temperatures.sources
            } else {
                result.openPoints.append("Temperatur: \(Limits.temperatureProblem(stated[0]))")
            }
        } else if stated.isEmpty, let fallback {
            result.temperatureCelsius = fallback.value
            result.sources += fallback.sources
        } else {
            result.openPoints.append("Temperatur: nicht eindeutig belegt, bitte selbst wählen.")
        }
    }

    private static func applyDuration(_ seconds: Int?, limit: Int, to result: inout ThermoSuggestion) {
        guard let seconds, seconds > 0 else {
            result.openPoints.append("Dauer: steht nicht im Rezept.")
            return
        }
        if seconds <= limit {
            result.seconds = seconds
        } else {
            result.openPoints.append(Limits.durationProblem(limit: limit))
        }
    }

    private static func liters(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "de_DE"))) + " Liter"
    }
}
