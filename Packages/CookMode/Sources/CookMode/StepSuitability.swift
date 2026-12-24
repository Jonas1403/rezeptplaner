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
            word("pürieren|püriere|püriert|mixen|mixe|mixt|durchmixen|aufmixen|mixer|pürierstab|stabmixer")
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
    /// Neben dem Pürieren oder vor dem Zerkleinern wird gegart, der Inhalt ist also womöglich heiß.
    var blendsHotFood = false
    /// Teilsatz, in dem der einzige Arbeitsgang steht. Leer, wenn er mehrmals vorkommt: Dann gilt keine Angabe sicher für alle.
    var clause = ""
    /// Der Arbeitsgang steht im ersten Teilsatz, davor wurde also nichts anderes genannt.
    var isFirstClause = false
    /// Temperaturen aus anderen Teilsätzen. Ob sie zum Arbeitsgang gehören, ist offen.
    var otherTemperatures: [Int] = []
    /// Stufe, die im Text steht.
    var statedSpeed: String?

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
        var chopsHotFood = false
        /// Zuletzt genannter Ort. Er gilt, bis ein anderer genannt wird.
        var place: Obstacle?

        let originals = clauses(of: text)
        let stripped = originals.map { clause in
            [negatedPlace, negatedOperation, harmlessWithout].reduce(clause) { $0.replacing(pattern: $1, with: " ") }
        }
        let hasOtherPlace = stripped.contains { clause in Obstacle.otherPlaces.contains { $0.applies(to: clause) } }

        for (index, clause) in stripped.enumerated() {
            if originals[index].matches(negatedStirring) { forbidsStirring = true }
            var operations = clause.matches(handTools) ? [] : MachineOperation.allCases
                .compactMap { operation in
                    clause.range(of: operation.pattern, options: [.regularExpression, .caseInsensitive]).map { (operation, $0.lowerBound) }
                }
                .sorted { $0.1 < $1.1 }
                .map(\.0)
            // „im Mixer zerkleinern“ ist ein Vorgang.
            if operations.contains(.puree) { operations.removeAll { $0 == .chop } }

            var blockers = Set(Obstacle.allCases.filter { $0.applies(to: clause) })
            if operations.contains(.chop), clause.matches(word("knochen|muskatnuss|muskatnüsse")) { blockers.insert(.tooHard) }
            if clause.matches(cutting) { obstacles.insert(.cutting) }

            let namesPan = clause.matches(panPlace)
            if let named = [Obstacle.oven, .grill, .microwave].first(where: blockers.contains) {
                // Vorheizen sagt noch nicht, wo der nächste Teilsatz spielt.
                if !clause.matches(preheating) { place = named }
            } else if namesPan {
                place = .pan
            } else if clause.matches(machinePlace) {
                place = nil
            }
            // Dünsten und Rösten gehören zum genannten Ort. Gekocht wird weder im Ofen noch auf dem Grill.
            if let place {
                let inPlace = operations.filter { $0 == .gentleHeat || $0 == .sear || ($0 == .cook && place != .oven && place != .grill && (place != .pan || namesPan)) }
                if !inPlace.isEmpty {
                    obstacles.insert(place)
                    operations.removeAll(where: inPlace.contains)
                    if place != .pan, operations.isEmpty { blockers.remove(.tooHot) }
                }
            }
            if clause.matches(leavingPlace) { place = nil }

            // „goldbraun“ und „200 °C“ gehören meist zum Ofen, auch wenn sie erst im nächsten Teilsatz stehen.
            if !blockers.isDisjoint(with: Obstacle.otherPlaces) {
                blockers.subtract([.pan, .tooHot])
            } else if hasOtherPlace {
                if !clause.matches(searing), !clause.isFrying { blockers.remove(.pan) }
                if operations.isEmpty, !namesPan { blockers.remove(.tooHot) }
            }

            let heatsBefore = mentioned.contains(where: \.isHeating) || obstacles.contains(where: \.isHeating)
            if operations.contains(.chop), heatsBefore || operations.prefix(while: { $0 != .chop }).contains(where: \.isHeating) {
                chopsHotFood = true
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

        // Rühren gehört beim Garen, Kneten und Pürieren dazu.
        if found.contains(where: { $0.operation.isHeating || $0.operation == .knead || $0.operation == .puree }) {
            found.removeAll { $0.operation == .stir }
        }
        // Nach dem Aufkochen bestimmt das weitere Garen die Einstellung. „Butter schmelzen und Nudeln kochen“ sind dagegen zwei Vorgänge.
        if let last = found.last(where: { $0.operation.isHeating && $0.operation != .sear && !$0.clause.matches(boilingUp) }) {
            found.removeAll { $0.operation == .cook && $0.index < last.index && $0.clause.matches(boilingUp) }
        }
        // „Im Dampfgaraufsatz garen“ ist ein Vorgang.
        let steamClauses = Set(found.filter { $0.operation == .steam }.map(\.index))
        found.removeAll { steamClauses.contains($0.index) && ($0.operation == .cook || $0.operation == .gentleHeat) }
        // Heizen setzt eine Stufe voraus (connect SKMC 1200 A1, S. 16), das Messer dreht also mit.
        if forbidsStirring, mentioned.contains(where: \.isHeating) {
            obstacles.insert(.constantStirring)
            found.removeAll { $0.operation.isHeating }
        }

        var operations: [MachineOperation] = []
        for match in found where !operations.contains(match.operation) { operations.append(match.operation) }

        let sorted = Obstacle.allCases.filter(obstacles.contains)
        let isHeated = mentioned.contains(where: \.isHeating) || sorted.contains(where: \.isHeating)
        var result = StepSuitability(
            verdict: verdict(operations: operations, obstacles: sorted, isNegated: isNegated),
            obstacles: sorted,
            blendsHotFood: chopsHotFood || (mentioned.contains(.puree) && isHeated)
        )
        switch result.verdict {
        case .blocked:
            result.possible = operations
        case .single:
            if found.count == 1 {
                result.clause = found[0].clause
                result.isFirstClause = found[0].index == 0
            }
            result.statedSpeed = text.range(of: "\\bstufe\\s*\\d+(?:[.,]\\d)?", options: [.regularExpression, .caseInsensitive])
                .map { text[$0].dropFirst("Stufe".count).trimmingCharacters(in: .whitespaces) }
            result.otherTemperatures = stripped
                .filter { $0 != result.clause && !$0.matches(coreTemperature) }
                .flatMap(temperatures(in:))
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

    /// Zeitangaben in Sekunden. Bei Bereichen gilt der untere Wert, wie beim Timer aus dem Import.
    static func durations(in text: String) -> [Int] {
        let number = "\\d+(?:,\\d+)?|" + numberWords.keys.sorted().joined(separator: "|")
        let pattern = "(?<![\\w/,.])(\(number))(?:\\s*(?:-|–|bis)\\s*(?:\(number)))?\\s*(stunden?|std|h|minuten?|min|sekunden?|sek)\\b\\.?(?:\\s*(?:und\\s+)?(\\d{1,2})\\s*min(?:uten?)?\\b)?"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            func group(_ index: Int) -> String? { Range(match.range(at: index), in: text).map { text[$0].lowercased() } }
            guard let value = group(1), let unit = group(2),
                  let amount = numberWords[value] ?? Double(value.replacingOccurrences(of: ",", with: ".")) else { return nil }
            let factor = unit.hasPrefix("m") ? 60.0 : (unit.hasPrefix("se") ? 1 : 3600)
            return Int((amount * factor).rounded()) + (group(3).flatMap(Int.init) ?? 0) * 60
        }
    }

    private static let numberWords: [String: Double] = [
        "eine": 1, "einer": 1, "halbe": 0.5, "halben": 0.5, "eine halbe": 0.5, "einer halben": 0.5,
        "eineinhalb": 1.5, "anderthalb": 1.5, "zwei": 2, "drei": 3, "vier": 4, "fünf": 5, "zehn": 10,
    ]

    /// Trennt nicht in „2,5 Stunden“, „15 Min. kochen“ und „1 Stunde und 30 Minuten“.
    private static func clauses(of text: String) -> [String] {
        text.precomposedStringWithCanonicalMapping
            .replacing(pattern: "[.,](?=\\D|$)(?!(?<=\\b(?:min|std|sek|ca)\\.)\\s*(?-i:[a-zäöü\\d]))|(?<!\\d)[.,](?=\\d)|[;:!?\\n]|(?<!\\bstunde\\s)(?<!\\bstunden\\s)\\bund\\b|\\bund\\b(?!\\s+\\d+\\s*min)|\\b(?:dann|danach|anschließend|aber|sondern)\\b", with: "\u{1}")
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

    fileprivate var isHeating: Bool { self != .cutting && self != .tooHard }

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
            clause.matches(word("frittieren|frittiere|frittiert|fritteuse|ausbacken|schwimmend|in heißem (?:öl|fett)\\b.{0,30}\\b(?:backen|garen)"))
        case .microwave:
            clause.matches(word("mikrowelle"))
        case .pan:
            clause.matches(searing) || clause.isFrying || (clause.matches(browning) && clause.matches(browningVerbs))
        case .tooHot:
            StepSuitability.temperatures(in: clause).contains { $0 > MonsieurCuisineLimits.maxTemperature.value }
        case .tooHard, .constantStirring, .cutting:
            false
        }
    }
}

private let cutting = word("schneiden|schneide|schneidet|würfeln|würfle|hobeln|hoble|reiben|reibe|raspeln|rasple|halbieren|vierteln")
private let handTools = word("von hand|per hand|mit den händen|mit der gabel|mit einer gabel")
private let panPlace = word("pfanne|bratpfanne|grillpfanne|wok")
/// Hier spielt der nächste Vorgang womöglich im Gerät.
private let machinePlace = word("topf|kochtopf|mixtopf|mixbehälter|kocheinsatz|dampfgaraufsatz|dampfgareinsatz|gerät|monsieur cuisine")
private let leavingPlace = word("(?:aus|von|vom)\\s+(?:dem |der )?(?:ofen|backofen|grill|mikrowelle|pfanne|herd|blech)|vom herd|herausnehmen")
private let preheating = word("vorheizen|vorgeheizt")
/// Mehr als das leichte Anbraten, das der Hersteller nennt.
private let searing = word("scharf anbraten|scharf braten|scharf an|flambieren|anbräunen|(?:allen|beiden) seiten\\b.{0,30}\\b(?:anbraten|an)|(?:kräftig|stark|rundum|rundherum)\\b.{0,15}\\b(?:anbraten|an)")
private let browning = word("knusprig|goldbraun")
/// „Knusprig servieren“ ist kein Bratvorgang.
private let browningVerbs = word("anbraten|anrösten|rösten|röste|dünsten|andünsten|erhitzen|garen|werden|wird|ist|sind")
private let boilingUp = word("aufkochen|zum kochen bringen")
let coreTemperature = word("kerntemperatur|im kern|innentemperatur")
private let negation = word("nicht|ohne|keine?|keine[mnrs]|nie|niemals|weder|(?:an)?statt\\b.{0,30}\\bzu")
/// Beschreibt die Zutat, nicht den Arbeitsgang.
private let harmlessWithout = word("ohne\\s+(?:knochen|haut|schale|kerne?|steine?|gräten|strunk|stiele?)")
private let negatedStirring = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren|gerührt|umgerührt)|(?:um)?rühren\\s+vermeiden")
/// Verneinung unmittelbar vor dem Verb, z. B. „nicht kochen“ oder „ohne zu rühren“.
private let negatedOperation = word("(?:nicht|nie|niemals|ohne)\\s+(?:mehr\\s+|zu\\s+)?(?:rühren|umrühren|umzurühren|kochen|aufkochen|köcheln|pürieren|mixen|kneten|anbraten|scharf anbraten|braten|goldbraun|knusprig|frittieren|grillen|backen)|(?:um)?rühren\\s+vermeiden")
/// „Nicht im Ofen, sondern im Topf“
private let negatedPlace = word("(?:nicht|nie|niemals|statt|anstatt)\\s+(?:im|in den|in der|in die|auf dem|auf den|unter dem)\\s+(?:ofen|backofen|grill|mikrowelle|pfanne)")

/// Trifft nur ganze Wörter.
private func word(_ alternatives: String) -> String {
    "\\b(?:\(alternatives))\\b"
}

extension String {
    func matches(_ pattern: String) -> Bool {
        range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Groß geschrieben ist „Braten“ meist das Fleischstück.
    fileprivate var isFrying: Bool {
        range(of: "\\bbraten\\b|^Braten Sie\\b", options: .regularExpression) != nil
            || (matches(word("brate|bratet")) && !matches(MachineOperation.sear.pattern))
    }

    fileprivate func replacing(pattern: String, with replacement: String) -> String {
        replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
    }
}
