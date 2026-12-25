import Core
import DesignSystem
import Foundation

/// Inhalt der Monsieur-Cuisine-Karte. Regeln und Texte: `docs/motion.md`, Abschnitt 4.
struct MonsieurCuisineAdvice: Sendable, Equatable {
    private(set) var headline: String
    /// Wie `headline`, für VoiceOver ausgeschrieben.
    private(set) var spokenHeadline: String
    private(set) var symbol: String
    private(set) var paragraphs: [String] = []
    private(set) var recipeProblems: [String] = []
    private(set) var suggestion: ThermoSuggestion?
    private(set) var notes: [String] = []
    private(set) var sources: [ManualSource] = []

    /// Der Hinweis zur Handbedienung gehört nur dorthin, wo es um Einstellungen geht.
    var showsDisclaimer: Bool { suggestion != nil || !recipeProblems.isEmpty }

    /// `nil`, wenn es zum Schritt nichts Hilfreiches zu sagen gibt.
    init?(step: RecipeStep) {
        let advice = ThermoAdvisor.advice(for: step)
        if let content = Self(advice) {
            self = content
            if advice.recipeProblems.isEmpty { return }
        } else if advice.recipeProblems.isEmpty {
            return nil
        } else {
            self.init(headline: "", symbol: "")
        }
        recipeProblems = advice.recipeProblems
        headline = "Einstellung im Rezept nicht übernehmen"
        spokenHeadline = headline
        symbol = "exclamationmark.triangle"
    }

    private init(headline: String, spokenHeadline: String? = nil, symbol: String, paragraphs: [String] = []) {
        self.headline = headline
        self.spokenHeadline = spokenHeadline ?? headline
        self.symbol = symbol
        self.paragraphs = paragraphs
    }

    private init?(_ advice: ThermoAdvice) {
        let suitability = advice.suitability
        let reasons = suitability.obstacles.map(\.reason)

        switch suitability.verdict {
        case .blocked(let obstacle):
            let possible = suitability.possible.isEmpty ? [] : ["Im Gerät möglich: \(Self.titles(suitability.possible))."]
            self.init(
                headline: obstacle.headline ?? obstacle.reason,
                symbol: obstacle == .pan ? "frying.pan" : "exclamationmark.triangle",
                paragraphs: reasons + possible
            )
        case .negated:
            self.init(
                headline: "Einstellung selbst wählen",
                symbol: "hand.raised",
                paragraphs: ["Im Schritt steht „nicht“ oder „ohne“. Das kann die App nicht sicher deuten und schlägt deshalb keine Werte vor."]
            )
        case .separate(let operations):
            self.init(
                headline: "Einzeln einstellen: \(Self.titles(operations))",
                symbol: "list.bullet",
                paragraphs: ["Der Schritt enthält mehrere Arbeitsgänge. Stelle jeden einzeln ein."] + reasons
            )
        case .partly(let operation):
            self.init(
                headline: "Im Gerät nur: \(operation.title)",
                symbol: "circle.lefthalf.filled",
                paragraphs: ["Den Rest erledigst du ohne das Gerät."] + reasons
            )
        case .single(let operation):
            guard let suggestion = advice.suggestion, suggestion.isHelpful else { return nil }
            self.init(
                headline: suggestion.headline(for: operation, separator: " · ", duration: Self.shortDuration),
                spokenHeadline: suggestion.headline(for: operation, separator: ", ", duration: DurationText.spoken),
                symbol: "dial.medium"
            )
            self.suggestion = suggestion
            notes = suggestion.notes
            sources = suggestion.sources
            return
        case .irrelevant:
            return nil
        }
        if suitability.blendsHotFood {
            notes = [ThermoAdvisor.hotPureeWarning.value]
            sources = ThermoAdvisor.hotPureeWarning.sources
        }
    }

    private static func titles(_ operations: [MachineOperation]) -> String {
        operations.map(\.title).joined(separator: ", ")
    }

    /// „30 Sek.“, „15 Min.“ oder „1:30 Min.“
    private static func shortDuration(seconds: Int) -> String {
        if seconds < 60 { return "\(seconds) Sek." }
        let rest = seconds % 60
        return rest == 0 ? "\(seconds / 60) Min." : "\(seconds / 60):\(rest < 10 ? "0" : "")\(rest) Min."
    }
}

extension ThermoSuggestion {
    /// Ohne einen einzigen Wert oder Hinweis lohnt sich keine Karte.
    fileprivate var isHelpful: Bool {
        program != nil || temperatureCelsius != nil || speed != nil || seconds != nil || !notes.isEmpty
    }

    fileprivate func headline(for operation: MachineOperation, separator: String, duration: (Int) -> String) -> String {
        var parts: [String] = []
        if let program {
            parts.append("Programm \(program)")
        } else {
            if let temperatureCelsius {
                parts.append(temperatureCelsius == 0 ? "ohne Temperatur" : "\(temperatureCelsius) °C")
            }
            if let speed, speed > 0 { parts.append("Stufe \(speed)") }
        }
        let open = openText
        guard !parts.isEmpty else { return [operation.title, open].compactMap(\.self).joined(separator: ": ") }
        if reverse == true { parts.append("Linkslauf") }
        if let seconds { parts.append(duration(seconds)) }
        if let open { parts.append(open) }
        return parts.joined(separator: separator)
    }

    private var openText: String? {
        let settings = openPoints.map(\.setting)
        switch (settings.contains(.temperature), settings.contains(.speed)) {
        case (true, true): return "Temperatur und Stufe selbst wählen"
        case (true, false): return "Temperatur selbst wählen"
        case (false, true): return "Stufe selbst wählen"
        case (false, false): return nil
        }
    }
}
