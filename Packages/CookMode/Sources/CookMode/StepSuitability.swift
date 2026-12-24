import Foundation

/// Arbeitsgänge, die die Bedienungsanleitungen unter „Bestimmungsgemäßer Gebrauch“ nennen
/// (connect SKMC 1200 A1, S. 4: Mixen, Aufschlagen, Rühren, Zerkleinern, Pürieren, Dampfgaren, Dünsten,
/// Kneten, Anbraten, Kochen).
enum MachineOperation: Sendable, Equatable, CaseIterable {
    case steam, knead, puree, whip, chop, sear, cook, gentleHeat, stir

    var isHeating: Bool {
        switch self {
        case .steam, .sear, .cook, .gentleHeat: true
        case .knead, .puree, .whip, .chop, .stir: false
        }
    }

    var title: String {
        switch self {
        case .steam: "Dampfgaren"
        case .knead: "Kneten"
        case .puree: "Pürieren"
        case .whip: "Aufschlagen"
        case .chop: "Zerkleinern"
        case .sear: "Leichtes Anbraten"
        case .cook: "Kochen"
        case .gentleHeat: "Sanftes Garen"
        case .stir: "Rühren"
        }
    }

    /// Nur Verbformen: „gekochte Kartoffeln“ oder „Backpulver“ sollen nichts auslösen.
    fileprivate var pattern: String {
        switch self {
        case .steam:
            word("dampfgaren|dampfgart|dämpfen|dämpfe|dämpft|über dampf garen|dampfgaraufsatz|dampfgareinsatz|dampfeinsatz")
        case .knead:
            word("kneten|knete|knetet|verkneten|verknete|verknetet|durchkneten")
        case .puree:
            word("pürieren|püriere|püriert|mixen|mixe|mixt")
        case .whip:
            word("(?:sahne|eiweiße?|eiklar|eischnee|mayonnaise)\\b.{0,60}\\b(?:schlagen|schlage|aufschlagen)|steif ?schlagen|emulgieren")
        case .chop:
            word("zerkleinern|zerkleinere|zerkleinert|hacken|hacke|hackt|zerhacken|mahlen|mahle")
        case .sear:
            word("anbraten|anrösten|mitrösten|rösten|(?:brate|bratet|röste|röstet)\\b.{0,60}\\ban")
        case .cook:
            word("kochen|koche|kocht|aufkochen|weichkochen|garkochen|einkochen")
        case .gentleHeat:
            word("köcheln|köchle|köchelt|simmern|dünsten|dünste|dünstet|andünsten|anschwitzen|erhitzen|erhitze|erhitzt|erwärmen|erwärme|erwärmt|schmelzen|garen|gar ziehen")
        case .stir:
            word("rühren|rühre|rührt|umrühren|verrühren|verrühre|verrührt|einrühren|unterrühren|mischen|mische|mischt|vermischen|vermengen|vermenge|verquirlen")
        }
    }
}

struct StepSuitability: Sendable, Equatable {
    enum Verdict: Sendable, Equatable {
        case suitable, unsuitable, unclear
    }

    let verdict: Verdict
    /// Begründung für die Anzeige.
    let reason: String
    /// Nur bei `suitable` gesetzt.
    var operation: MachineOperation?
    /// Teilsatz, in dem der Arbeitsgang steht.
    var clause = ""
    /// Der Arbeitsgang steht im ersten Teilsatz, davor wurde also nichts anderes genannt.
    var isFirstClause = false

    /// Beurteilt einen Schritt nach Stichwörtern. Im Zweifel `unclear`, denn nur `suitable` führt zu einem Vorschlag.
    static func assess(_ text: String) -> StepSuitability {
        var found: [(operation: MachineOperation, clause: String, index: Int)] = []
        var obstacles: [Obstacle] = []
        var hasHandwork = false
        var hasCutting = false
        var forbidsStirring = false
        var isNegated = false

        for (index, original) in clauses(of: text).enumerated() {
            var clause = original
            if clause.matches(negatedStirring) { forbidsStirring = true }
            let stripped = clause.replacing(pattern: negatedOperation, with: " ")
            if stripped != clause {
                isNegated = true
                clause = stripped
            }

            let byHand = clause.matches(handTools)
            if byHand || clause.matches(handwork) { hasHandwork = true }
            var operations = byHand ? [] : MachineOperation.allCases.filter { clause.matches($0.pattern) }
            let cuts = clause.matches(cutting)
            var obstacle = Obstacle.allCases.first { $0.applies(to: clause) }
            if obstacle == nil, operations.contains(.chop), clause.matches(word("knochen|muskatnuss|muskatnüsse")) {
                obstacle = .tooHard
            }

            // „nicht zu weich kochen“, „ohne Deckel köcheln“: Bezug der Verneinung ist nicht sicher erkennbar.
            if clause.matches(negation), obstacle != nil || cuts || !operations.isEmpty {
                return StepSuitability(verdict: .unclear, reason: "Der Schritt enthält eine Einschränkung („nicht“ oder „ohne“). Bitte selbst beurteilen.")
            }
            if let obstacle {
                obstacles.append(obstacle)
                operations = []
            }
            if cuts { hasCutting = true }
            found += operations.map { (operation: $0, clause: clause, index: index) }
        }

        if let obstacle = obstacles.first {
            guard found.isEmpty, !hasCutting else {
                return StepSuitability(verdict: .unclear, reason: "Nur ein Teil des Schritts passt zum Gerät. \(obstacle.reason)")
            }
            return StepSuitability(verdict: .unsuitable, reason: obstacle.reason)
        }
        if hasCutting {
            return StepSuitability(verdict: .unclear, reason: "Das Gerät zerkleinert. Gleichmäßige Stücke oder Scheiben sind für den Messereinsatz nicht belegt.")
        }

        // Rühren gehört beim Garen, Kneten und Pürieren dazu. Nach dem Aufkochen bestimmt das Köcheln die Einstellung.
        if found.contains(where: { $0.operation.isHeating || $0.operation == .knead || $0.operation == .puree }) {
            found.removeAll { $0.operation == .stir }
        }
        if found.contains(where: { $0.operation == .gentleHeat || $0.operation == .steam }) {
            found.removeAll { $0.operation == .cook }
        }
        if found.contains(where: { $0.operation == .steam }) {
            found.removeAll { $0.operation == .gentleHeat }
        }

        guard let match = found.last else {
            if hasHandwork && !isNegated {
                return StepSuitability(verdict: .unsuitable, reason: "Handarbeit oder Wartezeit, dafür braucht es das Gerät nicht.")
            }
            return StepSuitability(verdict: .unclear, reason: "Kein eindeutiger Arbeitsgang für das Gerät erkannt.")
        }
        guard found.allSatisfy({ $0.operation == match.operation }) else {
            return StepSuitability(verdict: .unclear, reason: "Der Schritt enthält mehrere Arbeitsgänge mit unterschiedlichen Einstellungen.")
        }
        // Heizen setzt eine Stufe voraus (connect SKMC 1200 A1, S. 16), das Messer dreht also mit.
        if forbidsStirring, match.operation.isHeating {
            return StepSuitability(verdict: .unclear, reason: "Der Schritt soll nicht gerührt werden, das Messer dreht beim Garen aber mit.")
        }
        return StepSuitability(
            verdict: .suitable,
            reason: "\(match.operation.title) ist im Monsieur Cuisine möglich.",
            operation: match.operation,
            clause: match.clause,
            isFirstClause: match.index == 0
        )
    }

    /// Temperaturangaben in °C. Bei Bereichen wie „80 bis 90 °C“ beide Werte.
    static func temperatures(in text: String) -> [Int] {
        guard let regex = try? NSRegularExpression(pattern: "(?:(\\d{2,3})\\s*(?:-|–|bis)\\s*)?\\b(\\d{2,3})\\s*(?:°|Grad\\b)", options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).flatMap { match in
            [1, 2].compactMap { group in Range(match.range(at: group), in: text).flatMap { Int(text[$0]) } }
        }
    }

    private static func clauses(of text: String) -> [String] {
        text.precomposedStringWithCanonicalMapping
            .replacing(pattern: "[.,;:!?\\n]|\\b(?:und|dann|danach|anschließend|aber|sondern)\\b", with: "\u{1}")
            .components(separatedBy: "\u{1}")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

/// Gründe, aus denen ein Teilsatz nicht zum Gerät passt.
private enum Obstacle: CaseIterable {
    case oven, grill, deepFrying, microwave, pan, tooHot, tooHard

    var reason: String {
        switch self {
        case .oven: "Backen und Garen im Ofen kann das Gerät nicht."
        case .grill: "Grillen kann das Gerät nicht."
        case .deepFrying: "Frittieren ist für das Gerät nicht vorgesehen."
        case .microwave: "Der Schritt braucht eine Mikrowelle."
        case .pan: "Zum Braten in der Pfanne ist das Gerät nicht geeignet, es brät nur leicht an."
        case .tooHot: "Der Schritt braucht mehr als die höchstens einstellbaren \(MonsieurCuisineLimits.maxTemperature.value) °C."
        // connect SKMC 1200 A1, S. 4: keine besonders harten Lebensmittel wie Knochen oder Muskatnüsse.
        case .tooHard: "So harte Lebensmittel darf das Gerät laut Anleitung nicht zerkleinern."
        }
    }

    func applies(to clause: String) -> Bool {
        switch self {
        case .oven:
            clause.matches(word("ofen|ofens|backofen|backofens|backrohr|backen|backe|backt|bäckt|gebacken|überbacken|gratinieren|blech|backblech|vorheizen|umluft|oberhitze|unterhitze|heißluftfritteuse|airfryer"))
        case .grill:
            clause.matches(word("grill|grillen|grille|grillt|gegrillt"))
        case .deepFrying:
            clause.matches(word("frittieren|frittiere|frittiert|fritteuse|ausbacken"))
        case .microwave:
            clause.matches(word("mikrowelle"))
        case .pan:
            clause.matches(word("pfanne|bratpfanne|grillpfanne|wok|scharf anbraten|scharf braten|scharf an|knusprig|goldbraun|flambieren"))
                // Groß geschrieben ist „Braten“ meist das Fleischstück.
                || clause.range(of: "\\bbraten\\b|^Braten Sie\\b", options: .regularExpression) != nil
                || (clause.matches(word("brate|bratet")) && !clause.matches(MachineOperation.sear.pattern))
        case .tooHot:
            StepSuitability.temperatures(in: clause).contains { $0 > MonsieurCuisineLimits.maxTemperature.value }
        case .tooHard:
            false
        }
    }
}

private let cutting = word("schneiden|schneide|schneidet|würfeln|würfle|hobeln|hoble|reiben|reibe|raspeln|rasple|halbieren|vierteln")
private let handTools = word("von hand|per hand|mit den händen|mit der gabel|mit einer gabel")
private let handwork = word("kühlschrank|kalt ?stellen|kühl ?stellen|gefrierfach|einfrieren|abkühlen|auskühlen|ruhen|gehen lassen|marinieren|ziehen lassen|servieren|anrichten|garnieren|bestreuen|ausrollen|formen|schälen|abgießen|abtropfen|waschen|unterheben|unterziehen|zerstampfen|stampfen")
private let negation = word("nicht|ohne|keine?|keine[mnrs]|nie|niemals|statt|anstatt|weder")
private let negatedStirring = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren)")
/// Verneinung unmittelbar vor dem Verb, z. B. „nicht kochen“ oder „ohne zu rühren“.
private let negatedOperation = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren|kochen|aufkochen|köcheln|pürieren|mixen|kneten|anbraten|backen)")

/// Trifft nur ganze Wörter.
private func word(_ alternatives: String) -> String {
    "\\b(?:\(alternatives))\\b"
}

extension String {
    func matches(_ pattern: String) -> Bool {
        range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    fileprivate func replacing(pattern: String, with replacement: String) -> String {
        replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
    }
}
