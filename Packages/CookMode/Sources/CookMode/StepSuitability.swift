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

/// Was ein Schritt für das Gerät bedeutet. Regeln: `docs/motion.md`, Abschnitt 4.
struct StepSuitability: Sendable, Equatable {
    enum Verdict: Sendable, Equatable {
        /// Etwas im Schritt darf oder kann das Gerät nicht.
        case blocked(Obstacle)
        /// „nicht“ oder „ohne“ beim Arbeitsgang, der Bezug ist nicht sicher erkennbar.
        case negated
        /// Mehrere Arbeitsgänge mit verschiedenen Einstellungen, in Textreihenfolge.
        case separate([MachineOperation])
        /// Ein Arbeitsgang, der Rest geht ohne das Gerät.
        case partly(MachineOperation)
        /// Genau ein Arbeitsgang. Nur dafür gibt es einen Vorschlag.
        case single(MachineOperation)
        /// Kein Fall für das Gerät.
        case irrelevant
    }

    let verdict: Verdict
    /// Alles, was das Gerät im Schritt nicht übernimmt, das Wichtigste zuerst.
    var obstacles: [Obstacle] = []
    /// Bei `blocked`: Arbeitsgänge, die trotzdem im Gerät gehen.
    var possible: [MachineOperation] = []
    /// Neben dem Pürieren wird auch gegart, der Inhalt ist also womöglich heiß.
    var pureesHotFood = false
    /// Teilsatz, in dem der einzige Arbeitsgang steht.
    var clause = ""
    /// Der Arbeitsgang steht im ersten Teilsatz, davor wurde also nichts anderes genannt.
    var isFirstClause = false

    var operation: MachineOperation? {
        if case .single(let operation) = verdict { operation } else { nil }
    }

    /// Beurteilt einen Schritt nach Stichwörtern.
    static func assess(_ text: String) -> StepSuitability {
        var found: [(operation: MachineOperation, clause: String, index: Int)] = []
        var mentioned: Set<MachineOperation> = []
        var obstacles: Set<Obstacle> = []
        var forbidsStirring = false
        var isNegated = false

        let originals = clauses(of: text)
        let stripped = originals.map { $0.replacing(pattern: negatedPlace, with: " ").replacing(pattern: negatedOperation, with: " ") }
        let hasOtherPlace = stripped.contains { clause in Obstacle.otherPlaces.contains { $0.applies(to: clause) } }

        for (index, clause) in stripped.enumerated() {
            if originals[index].matches(negatedStirring) { forbidsStirring = true }
            let operations = clause.matches(handTools) ? [] : MachineOperation.allCases
                .compactMap { operation in
                    clause.range(of: operation.pattern, options: [.regularExpression, .caseInsensitive]).map { (operation, $0.lowerBound) }
                }
                .sorted { $0.1 < $1.1 }
                .map(\.0)

            var blockers = Set(Obstacle.allCases.filter { $0.applies(to: clause) })
            if operations.contains(.chop), clause.matches(word("knochen|muskatnuss|muskatnüsse")) { blockers.insert(.tooHard) }
            if clause.matches(cutting) { obstacles.insert(.cutting) }
            // „goldbraun“ und „200 °C“ gehören meist zum Ofen, auch wenn sie erst im nächsten Teilsatz stehen.
            if !blockers.isDisjoint(with: Obstacle.otherPlaces) {
                blockers.subtract([.pan, .tooHot])
            } else if hasOtherPlace {
                if !Obstacle.pan.applies(to: clause.replacing(pattern: browning, with: " ")) { blockers.remove(.pan) }
                if operations.isEmpty { blockers.remove(.tooHot) }
            }

            guard blockers.isEmpty else {
                obstacles.formUnion(blockers)
                continue
            }
            mentioned.formUnion(operations)
            // „nicht zu weich kochen“, „ohne Deckel köcheln“
            if !operations.isEmpty, clause.matches(negation) {
                isNegated = true
            } else {
                found += operations.map { (operation: $0, clause: clause, index: index) }
            }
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
        // Heizen setzt eine Stufe voraus (connect SKMC 1200 A1, S. 16), das Messer dreht also mit.
        if forbidsStirring, mentioned.contains(where: \.isHeating) {
            obstacles.insert(.constantStirring)
            found.removeAll { $0.operation.isHeating }
        }

        var operations: [MachineOperation] = []
        for match in found where !operations.contains(match.operation) { operations.append(match.operation) }

        let sorted = Obstacle.allCases.filter(obstacles.contains)
        let isHeated = mentioned.contains(where: \.isHeating) || sorted.contains { $0 != .cutting && $0 != .tooHard }
        var result = StepSuitability(
            verdict: verdict(operations: operations, obstacles: sorted, isNegated: isNegated),
            obstacles: sorted,
            pureesHotFood: mentioned.contains(.puree) && isHeated
        )
        switch result.verdict {
        case .blocked:
            result.possible = operations
        case .single:
            result.clause = found.last?.clause ?? ""
            result.isFirstClause = found.last?.index == 0
        case .negated, .separate, .partly, .irrelevant:
            break
        }
        return result
    }

    private static func verdict(operations: [MachineOperation], obstacles: [Obstacle], isNegated: Bool) -> Verdict {
        if let first = obstacles.first, first.headline != nil { return .blocked(first) }
        if isNegated { return .negated }
        guard let operation = operations.first else { return .irrelevant }
        if operations.count > 1 { return .separate(operations) }
        return obstacles.isEmpty ? .single(operation) : .partly(operation)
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

/// Gründe, aus denen ein Teil des Schritts nicht ins Gerät gehört. Die Reihenfolge ist die Rangfolge.
enum Obstacle: Sendable, Equatable, CaseIterable {
    case tooHard, deepFrying, tooHot, constantStirring, pan, oven, grill, microwave, cutting

    /// Hier gart etwas anderes als das Gerät.
    fileprivate static let otherPlaces: Set<Obstacle> = [.oven, .grill, .microwave, .deepFrying]

    /// Nur, wenn der Hinweis allein schon wichtig ist. Ofen und Schneiden sind es nicht.
    var headline: String? {
        switch self {
        case .tooHard: "Nicht im Gerät zerkleinern"
        case .deepFrying: "Nicht im Gerät frittieren"
        case .tooHot: "Nicht im Gerät: über \(MonsieurCuisineLimits.maxTemperature.value) °C nötig"
        case .constantStirring: "Im Topf garen: Das Messer rührt mit"
        case .pan: "In der Pfanne braten"
        case .oven, .grill, .microwave, .cutting: nil
        }
    }

    var reason: String {
        switch self {
        // connect SKMC 1200 A1, S. 4: keine besonders harten Lebensmittel wie Knochen oder Muskatnüsse.
        case .tooHard: "So harte Lebensmittel darf das Gerät laut Anleitung nicht zerkleinern."
        case .deepFrying: "Frittieren ist für das Gerät nicht vorgesehen."
        case .tooHot: "Der Schritt braucht mehr als die höchstens einstellbaren \(MonsieurCuisineLimits.maxTemperature.value) °C."
        case .constantStirring: "Der Schritt soll nicht gerührt werden, das Messer dreht beim Garen aber mit."
        case .pan: "Zum Braten in der Pfanne ist das Gerät nicht geeignet, es brät nur leicht an."
        case .oven: "Backen und Garen im Ofen kann das Gerät nicht."
        case .grill: "Grillen kann das Gerät nicht."
        case .microwave: "Der Schritt braucht eine Mikrowelle."
        case .cutting: "Das Gerät zerkleinert. Gleichmäßige Stücke oder Scheiben sind für den Messereinsatz nicht belegt."
        }
    }

    /// Aus dem Teilsatz allein erkennbar. `tooHard`, `constantStirring` und `cutting` ermittelt `assess`.
    fileprivate func applies(to clause: String) -> Bool {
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
            clause.matches(panWords) || clause.matches(browning)
                // Groß geschrieben ist „Braten“ meist das Fleischstück.
                || clause.range(of: "\\bbraten\\b|^Braten Sie\\b", options: .regularExpression) != nil
                || (clause.matches(word("brate|bratet")) && !clause.matches(MachineOperation.sear.pattern))
        case .tooHot:
            StepSuitability.temperatures(in: clause).contains { $0 > MonsieurCuisineLimits.maxTemperature.value }
        case .tooHard, .constantStirring, .cutting:
            false
        }
    }
}

private let cutting = word("schneiden|schneide|schneidet|würfeln|würfle|hobeln|hoble|reiben|reibe|raspeln|rasple|halbieren|vierteln")
private let handTools = word("von hand|per hand|mit den händen|mit der gabel|mit einer gabel")
private let panWords = word("pfanne|bratpfanne|grillpfanne|wok|scharf anbraten|scharf braten|scharf an|flambieren")
private let browning = word("knusprig|goldbraun")
private let negation = word("nicht|ohne|keine?|keine[mnrs]|nie|niemals|statt|anstatt|weder")
private let negatedStirring = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren)")
/// Verneinung unmittelbar vor dem Verb, z. B. „nicht kochen“ oder „ohne zu rühren“.
private let negatedOperation = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren|kochen|aufkochen|köcheln|pürieren|mixen|kneten|anbraten|scharf anbraten|braten|goldbraun|knusprig|frittieren|grillen|backen)")
/// „Nicht im Ofen, sondern im Topf“
private let negatedPlace = word("(?:nicht|nie|niemals)\\s+(?:im|in den|in der|in die|auf dem|auf den|unter dem)\\s+(?:ofen|backofen|grill|mikrowelle|pfanne)")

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
