import Foundation

/// Vergleichsschlüssel für Zutatennamen. Hängt nur vom Namen ab, damit abgehakte Positionen stabil bleiben.
enum IngredientNameKey {
    static func make(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map { singular(String($0)) }
            .joined(separator: " ")
    }

    /// Bewusst eine feste Liste statt allgemeiner Endungsregeln: Diese würden etwa "Kräuter" und "Kraut" verwechseln.
    /// Zusammensetzungen werden über das Wortende erkannt ("Kirschtomaten" wird zu "kirschtomate").
    private static func singular(_ word: String) -> String {
        guard let match = plurals.first(where: { word.hasSuffix($0.plural) }) else { return word }
        return String(word.dropLast(match.plural.count)) + match.singular
    }

    private static let plurals: [(plural: String, singular: String)] = [
        ("äpfel", "apfel"),
        ("aprikosen", "aprikose"),
        ("auberginen", "aubergine"),
        ("avocados", "avocado"),
        ("bananen", "banane"),
        ("beeren", "beere"),
        ("birnen", "birne"),
        ("blätter", "blatt"),
        ("bohnen", "bohne"),
        ("champignons", "champignon"),
        ("chilis", "chili"),
        ("datteln", "dattel"),
        ("eier", "ei"),
        ("erbsen", "erbse"),
        ("feigen", "feige"),
        ("garnelen", "garnele"),
        ("gurken", "gurke"),
        ("karotten", "karotte"),
        ("kartoffeln", "kartoffel"),
        ("kirschen", "kirsche"),
        ("kürbisse", "kürbis"),
        ("limetten", "limette"),
        ("linsen", "linse"),
        ("mandeln", "mandel"),
        ("mangos", "mango"),
        ("möhren", "möhre"),
        ("nudeln", "nudel"),
        ("nüsse", "nuss"),
        ("oliven", "olive"),
        ("orangen", "orange"),
        ("pfirsiche", "pfirsich"),
        ("pflaumen", "pflaume"),
        ("pilze", "pilz"),
        ("schalotten", "schalotte"),
        ("schoten", "schote"),
        ("stangen", "stange"),
        ("tomaten", "tomate"),
        ("tortillas", "tortilla"),
        ("zehen", "zehe"),
        ("zitronen", "zitrone"),
        ("zucchinis", "zucchini"),
        ("zwiebeln", "zwiebel"),
    ]
}
