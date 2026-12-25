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

    /// Eine Einstellung, die sich nicht belegen lässt und am Gerät selbst zu wählen ist.
    struct OpenPoint: Sendable, Equatable {
        enum Setting: Sendable, Equatable {
            case temperature, speed, duration, direction
        }

        let setting: Setting
        let text: String
    }

    var origin: Origin
    var temperatureCelsius: Int?
    var speed: Int?
    var seconds: Int?
    var reverse: Bool?
    var attachment: String?
    /// Automatikprogramm am Gerät, falls es eines für alle Modelle gibt.
    var program: String?
    var openPoints: [OpenPoint] = []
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
    /// Nur bei Schritten mit genau einem Arbeitsgang.
    let suggestion: ThermoSuggestion?
    /// Warum die Einstellung aus dem Rezept verworfen wurde.
    let recipeProblems: [String]
}

enum ThermoAdvisor {
    private typealias Limits = MonsieurCuisineLimits
    private typealias OpenPoint = ThermoSuggestion.OpenPoint

    /// connect SKMC 1200 A1, S. 16 (Temperatur auf 0) und S. 14 (10 Sekunden warten).
    static let hotPureeWarning = Sourced(
        "Nach dem Kochen zuerst die Temperatur auf 0 stellen. Nach dem Pürieren etwa 10 Sekunden warten, dann den Deckel öffnen.",
        .connect(16), .connect(14)
    )

    static func advice(for step: RecipeStep) -> ThermoAdvice {
        let suitability = StepSuitability.assess(step.text)
        let problems = step.thermo.map(Limits.violations(in:)) ?? []
        guard let operation = suitability.operation else {
            return ThermoAdvice(suitability: suitability, suggestion: nil, recipeProblems: problems)
        }
        // Eine reine Zeitangabe ist noch keine Geräteeinstellung.
        if let thermo = step.thermo, problems.isEmpty, thermo.temperatureCelsius != nil || thermo.speed != nil {
            return ThermoAdvice(suitability: suitability, suggestion: fromRecipe(thermo, operation: operation), recipeProblems: [])
        }
        let suggestion = fromManual(operation, suitability: suitability, seconds: step.timerSeconds)
        return ThermoAdvice(suitability: suitability, suggestion: suggestion, recipeProblems: problems)
    }

    private static func fromRecipe(_ thermo: ThermoStep, operation: MachineOperation) -> ThermoSuggestion {
        ThermoSuggestion(
            origin: .recipe,
            temperatureCelsius: thermo.temperatureCelsius,
            speed: thermo.speed.map { Int($0) },
            seconds: thermo.seconds,
            reverse: thermo.reverse,
            attachment: thermo.attachment,
            notes: operation == .puree ? [hotPureeWarning.value] : [],
            sources: operation == .puree ? hotPureeWarning.sources : []
        )
    }

    private static func fromManual(_ operation: MachineOperation, suitability: StepSuitability, seconds: Int?) -> ThermoSuggestion {
        var result = ThermoSuggestion(origin: .manual)
        var maxSeconds = Limits.maxSeconds.value
        let stated = StepSuitability.temperatures(in: suitability.clause)

        switch operation {
        case .cook where suitability.usesBasket, .gentleHeat where suitability.usesBasket:
            let isCooking = operation == .cook
            applyTemperature(from: suitability.clause, fallback: isCooking ? Limits.basketTemperature : nil, to: &result)
            if !isCooking, stated.isEmpty {
                result.openPoints = [OpenPoint(setting: .temperature, text: "Temperatur: Die Anleitung nennt \(Limits.basketTemperature.value) °C nur als Beispiel zum Kochen.")]
                result.sources += Limits.basketTemperature.sources
            }
            result.speed = Limits.basketSpeed.value
            result.attachment = "Kocheinsatz"
            result.notes.append("Mindestens \(Limits.basketMinWaterMilliliters.value) ml Wasser in den Mixbehälter füllen.")
            result.sources += Limits.basketSpeed.sources
            applyFillLimit(to: &result)

        case .cook where suitability.context.names(only: "reis", with: riceWords) && [[], [Limits.riceTemperature.value]].contains(stated):
            applyTemperature(from: suitability.clause, fallback: Limits.riceTemperature, to: &result)
            result.speed = Limits.riceSpeed.value
            result.reverse = true
            maxSeconds = Limits.riceMaxSeconds.value
            result.notes.append("Werte aus dem Programm „Reis kochen“, das nur der smart hat. Bei anderen Modellen von Hand einstellen.")
            result.sources += Limits.riceSpeed.sources
            applyFillLimit(to: &result)

        case .cook, .gentleHeat:
            applyTemperature(from: suitability.clause, fallback: nil, to: &result)
            result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: nicht belegt, mit Temperatur höchstens Stufe \(Limits.maxSpeedWithHeat.value)."))
            result.sources += Limits.maxSpeedWithHeat.sources
            addReverseHint(to: &result)
            applyFillLimit(to: &result)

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
            result.attachment = suitability.usesBasket ? "Kocheinsatz" : "Dampfgaraufsatz"
            maxSeconds = Limits.steamMaxSeconds.value
            let water = suitability.usesBasket ? "\(Limits.steamBasketWaterMilliliters.value) ml" : "\(Limits.steamWaterLiters.value) Liter"
            result.notes.append("\(water) Wasser in den Mixbehälter füllen. Die Stufe gibt das Programm vor.")
            result.sources += Limits.steamTemperature.sources
                + (suitability.usesBasket ? Limits.steamBasketWaterMilliliters.sources : Limits.steamWaterLiters.sources)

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
            result.notes.append(hotPureeWarning.value)
            result.sources += Limits.pureeSpeed.sources + Limits.maxSecondsFast.sources + hotPureeWarning.sources

        case .chop:
            let settings = Limits.chopping.value.filter { suitability.context.names(only: $0.pattern, with: choppingWords) }
            if settings.count == 1 {
                result.speed = settings[0].speed
                result.notes.append("Herstellerangabe für \(settings[0].hint).")
                result.sources += Limits.chopping.sources
                maxSeconds = Limits.maxSeconds(forSpeed: Double(settings[0].speed))
            } else {
                result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: für diese Zutaten nicht belegt."))
            }

        case .whip:
            result.attachment = "Rühraufsatz"
            if suitability.context.names(only: "sahne|schlagsahne", with: creamWords) {
                result.speed = Limits.creamSpeed.value
                result.sources += Limits.creamSpeed.sources
            } else {
                result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: nicht belegt, mit Rühraufsatz höchstens Stufe \(Limits.maxSpeedWhisk.value)."))
            }
            result.openPoints.append(OpenPoint(setting: .direction, text: "Drehrichtung: in der Anleitung nicht genannt."))
            result.notes.append("Mindestens \(Limits.creamMinGrams.value) g Sahne oder \(Limits.eggWhiteMinCount.value) Eiweiß. Turbo nicht verwenden.")
            result.sources += Limits.maxSpeedWhisk.sources + Limits.creamMinGrams.sources

        case .stir:
            result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: nicht belegt, im Linkslauf höchstens Stufe \(Limits.maxSpeedReverse.value)."))
            addReverseHint(to: &result)
        }

        respectStatedValues(stated, operation: operation, suitability: suitability, in: &result)
        applyDuration(seconds, suitability: suitability, limit: maxSeconds, to: &result)
        result.sources = result.sources.reduce(into: []) { unique, source in
            if !unique.contains(source) { unique.append(source) }
        }
        return result
    }

    /// Für einzelne Speisen nennt die Anleitung keine Drehrichtung, deshalb nur ihr Wortlaut als Hinweis.
    private static func addReverseHint(to result: inout ThermoSuggestion) {
        result.notes.append("Laut Anleitung dient der Linkslauf „dem schonenden Rühren von Lebensmitteln, die nicht zerkleinert werden sollen“.")
        result.sources += Limits.maxSpeedReverse.sources
    }

    private static func applyFillLimit(to result: inout ThermoSuggestion) {
        result.notes.append("Höchstens \(liters(Limits.maxFillLiters.value)) insgesamt einfüllen.")
        result.sources += Limits.maxFillLiters.sources
    }

    /// Eine eindeutige Temperatur aus dem Rezept geht vor, sonst gilt die Herstellerangabe.
    private static func applyTemperature(from clause: String, fallback: Sourced<Int>?, to result: inout ThermoSuggestion) {
        let stated = StepSuitability.temperatures(in: clause)
        if !stated.isEmpty, clause.matches(coreTemperature) {
            result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: Im Rezept steht nur die Kerntemperatur, sie ist keine Einstellung."))
            return
        }
        if stated.count == 1 {
            if Limits.temperatures.value.contains(stated[0]) {
                result.temperatureCelsius = stated[0]
                result.sources += Limits.temperatures.sources
            } else {
                result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: \(Limits.temperatureProblem(stated[0]))"))
            }
        } else if stated.isEmpty, let fallback {
            result.temperatureCelsius = fallback.value
            result.sources += fallback.sources
        } else if stated.isEmpty {
            result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: nicht belegt."))
        } else {
            result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: Im Rezept steht \(list(stated, in: clause))."))
        }
    }

    /// Temperatur und Stufe aus dem Rezept werden nie still durch belegte Werte ersetzt oder weggelassen.
    private static func respectStatedValues(
        _ stated: [Int],
        operation: MachineOperation,
        suitability: StepSuitability,
        in result: inout ThermoSuggestion
    ) {
        if !suitability.otherTemperatures.isEmpty {
            let values = suitability.otherTemperatures.map { "\($0) °C" }.joined(separator: ", ")
            result.temperatureCelsius = nil
            result.program = nil
            result.openPoints.removeAll { $0.setting == .temperature }
            result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: Im Schritt steht \(values), aber nicht direkt bei diesem Arbeitsgang."))
        }
        if let speed = suitability.statedSpeed, speed != result.speed.map(String.init) {
            let manual = result.speed.map { "die App kennt als Herstellerangabe Stufe \($0)" } ?? "für diesen Arbeitsgang ist keine belegt"
            result.speed = nil
            result.program = nil
            result.reverse = nil
            result.openPoints.removeAll { $0.setting == .speed }
            result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: Im Rezept steht Stufe \(speed), \(manual)."))
        }
        if suitability.statesReverse, result.reverse != true {
            result.reverse = nil
            result.program = nil
            result.openPoints.removeAll { $0.setting == .direction }
            result.openPoints.append(OpenPoint(setting: .direction, text: "Drehrichtung: Im Rezept steht Linkslauf, er geht nur bis Stufe \(Limits.maxSpeedReverse.value)."))
            result.sources += Limits.maxSpeedReverse.sources
            if let speed = result.speed, speed > Limits.maxSpeedReverse.value {
                result.speed = nil
                result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: für diesen Arbeitsgang im Linkslauf nicht belegt."))
            }
        }
        guard !stated.isEmpty else { return }
        switch operation {
        case .steam, .sear:
            let fixed = operation == .steam ? Limits.steamTemperature.value : Limits.searTemperature.value
            guard stated != [fixed] else { return }
            let values = list(stated, in: suitability.clause)
            result.temperatureCelsius = nil
            result.program = nil
            result.speed = nil
            result.openPoints.removeAll { $0.setting == .temperature }
            result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: Im Rezept steht \(values), belegt ist für diesen Arbeitsgang nur \(fixed) °C."))
            if operation == .sear, suitability.statedSpeed == nil {
                result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: nicht belegt, mit Temperatur höchstens Stufe \(Limits.maxSpeedWithHeat.value)."))
            }
        case .knead, .puree, .whip, .chop, .stir:
            // „Mit 37 °C warmem Wasser verkneten“ beschreibt die Zutat, nicht das Gerät.
            if suitability.clause.matches("\\bbei\\s+(?:ca\\.?\\s+|etwa\\s+)?\\d") {
                applyTemperature(from: suitability.clause, fallback: nil, to: &result)
            } else {
                result.openPoints.append(OpenPoint(setting: .temperature, text: "Temperatur: Im Rezept steht \(list(stated, in: suitability.clause)), das beschreibt womöglich nur die Zutat."))
            }
            result.program = nil
            result.speed = nil
            result.reverse = nil
            result.openPoints.removeAll { $0.setting == .speed }
            result.openPoints.append(OpenPoint(setting: .speed, text: "Stufe: für diesen Arbeitsgang mit Temperatur nicht belegt, höchstens Stufe \(Limits.maxSpeedWithHeat.value)."))
            result.sources += Limits.maxSpeedWithHeat.sources
        case .cook, .gentleHeat:
            break
        }
    }

    /// „80 bis 90 °C“, wenn es im Text ein Bereich ist, sonst eine Aufzählung.
    private static func list(_ temperatures: [Int], in clause: String) -> String {
        if temperatures.count == 2, clause.matches("\\d\\s*(?:°\\s*C?|Grad)?\\s*(?:-|–|bis)\\s*\\d{2,3}\\s*(?:°|Grad)") {
            return "\(temperatures[0]) bis \(temperatures[1]) °C"
        }
        return temperatures.map { "\($0) °C" }.joined(separator: ", ")
    }

    /// Der Timer des Schritts kann zu einem anderen Vorgang gehören, etwa zum Abkühlen.
    private static func applyDuration(_ seconds: Int?, suitability: StepSuitability, limit: Int, to result: inout ThermoSuggestion) {
        let hasTimer = (seconds ?? 0) > 0
        guard hasTimer || suitability.statesDuration else {
            result.openPoints.append(OpenPoint(setting: .duration, text: "Dauer: steht nicht im Rezept."))
            return
        }
        guard let seconds, Set(StepSuitability.durations(in: suitability.clause)) == [seconds], !suitability.clause.matches(otherTime) else {
            result.openPoints.append(OpenPoint(setting: .duration, text: "Dauer: Die Zeit im Schritt lässt sich diesem Arbeitsgang nicht sicher zuordnen."))
            return
        }
        if seconds <= limit {
            result.seconds = seconds
        } else {
            result.openPoints.append(OpenPoint(setting: .duration, text: Limits.durationProblem(limit: limit)))
        }
    }

    private static func liters(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "de_DE"))) + " Liter"
    }
}

/// Wörter, die an der Zutat nichts ändern. Alles andere im Teilsatz gilt als weitere, nicht belegte Zutat.
private let neutralWords = "auf|stufe|den|die|das|dem|der|ein|eine|einen|im|in|mit|ca|etwa|circa|g|kg|ml|l|gramm|liter|minuten?|min|stunden?|std|sekunden?|sek|bis|bei|c|kurz|lang|lassen|geschälten?|halbierten?|gewaschenen?|schälen|waschen|abspülen|abziehen|putzen|dann"
private let riceWords = neutralWords + "|kochen|koche|kocht|garkochen|weichkochen|topf|wasser|salzwasser|gesalzenem|salz|weich|gar|zugedeckt|linkslauf|mixbehälter|geben"
private let choppingWords = neutralWords + "|zerkleinern|zerkleinere|zerkleinert|hacken|hacke|hackt|zerhacken|linkslauf|fein|grob|sehr|klein|stücken?|stückchen|roten?|weißen?|gelben?"
private let creamWords = neutralWords + "|kalte|gekühlte|steif|halbsteif|schlagen|schlage|aufschlagen|rühraufsatz"

extension String {
    /// Der Teilsatz nennt genau diese Zutat und sonst nur Wörter aus `neutral`.
    fileprivate func names(only ingredient: String, with neutral: String) -> Bool {
        let words = lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        return words.contains { $0.matches("^(?:\(ingredient))$") }
            && words.allSatisfy { $0.matches("^(?:\(ingredient)|\(neutral))$") }
    }
}
