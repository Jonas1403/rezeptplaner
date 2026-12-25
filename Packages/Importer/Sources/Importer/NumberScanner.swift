import Foundation

/// Liest Zahlen in den in Rezepten üblichen Schreibweisen: 1/2, ½, 1 1/2, 1½, 0,5 und 1.000.
enum NumberScanner {
    static let vulgarFractions: [Character: Double] = [
        "½": 1.0 / 2, "¼": 1.0 / 4, "¾": 3.0 / 4, "⅓": 1.0 / 3, "⅔": 2.0 / 3,
        "⅛": 1.0 / 8, "⅜": 3.0 / 8, "⅝": 5.0 / 8, "⅞": 7.0 / 8, "⅕": 1.0 / 5, "⅙": 1.0 / 6,
    ]

    private static let words: [String: Double] = [
        "ein": 1, "eine": 1, "einen": 1, "einer": 1, "einem": 1, "zwei": 2, "drei": 3, "vier": 4, "fünf": 5,
        "sechs": 6, "sieben": 7, "acht": 8, "neun": 9, "zehn": 10, "zwölf": 12,
        "halbe": 0.5, "halber": 0.5, "halben": 0.5, "halbes": 0.5,
        "anderthalb": 1.5, "eineinhalb": 1.5, "zweieinhalb": 2.5,
    ]

    static func startsNumber(_ character: Character) -> Bool {
        isDigit(character) || vulgarFractions[character] != nil
    }

    /// Zahl in Ziffern am Anfang des Textes, dazu der Rest dahinter.
    static func scan(_ text: Substring) -> (value: Double, rest: Substring)? {
        let text = text.drop(while: \.isWhitespace)
        guard let first = text.first else { return nil }
        if let fraction = vulgarFractions[first] { return (fraction, text.dropFirst()) }

        let digits = text.prefix(while: isDigit)
        guard !digits.isEmpty, digits.count <= 6, let whole = Double(digits) else { return nil }
        let rest = text[digits.endIndex...]

        if let (denominator, end) = denominator(rest), denominator > 0 { return (whole / denominator, end) }

        let afterSpace = rest.drop(while: \.isWhitespace)
        if let next = afterSpace.first, let fraction = vulgarFractions[next] {
            return (whole + fraction, afterSpace.dropFirst())
        }
        if afterSpace.startIndex > rest.startIndex {
            let numeratorDigits = afterSpace.prefix(while: isDigit)
            if let numerator = Double(numeratorDigits),
               let (denominator, end) = denominator(afterSpace[numeratorDigits.endIndex...]),
               numerator < denominator {
                return (whole + numerator / denominator, end)
            }
        }
        if let separator = rest.first, separator == "," || separator == "." {
            let decimals = rest.dropFirst().prefix(while: isDigit)
            if !decimals.isEmpty {
                let end = rest[decimals.endIndex...]
                if separator == ".", decimals.count == 3, digits.count <= 3, whole > 0 {
                    let thousands = whole * 1000 + (Double(decimals) ?? 0)
                    let fraction = end.first == "," ? end.dropFirst().prefix(while: isDigit) : ""
                    guard let value = Double("0.\(fraction)"), !fraction.isEmpty else { return (thousands, end) }
                    return (thousands + value, end[fraction.endIndex...])
                }
                return Double("\(digits).\(decimals)").map { ($0, end) }
            }
        }
        return (whole, rest)
    }

    /// Zahl aus einem Eingabefeld, `nil`, wenn noch etwas anderes darin steht.
    static func value(of text: String) -> Double? {
        guard let (value, rest) = scan(text[...]), rest.allSatisfy(\.isWhitespace) else { return nil }
        return value
    }

    /// Ausgeschriebene Zahl am Anfang, etwa "eine halbe" oder "zwei".
    static func scanWord(_ text: Substring) -> (value: Double, rest: Substring)? {
        let text = text.drop(while: \.isWhitespace)
        let (word, rest) = nextWord(text)
        guard let value = words[word], rest.first?.isWhitespace == true else { return nil }
        let (following, afterFollowing) = nextWord(rest.drop(while: \.isWhitespace))
        if value == 1 {
            if following.hasPrefix("halbe") { return (0.5, afterFollowing) }
            if following == "viertel" { return (0.25, afterFollowing) }
            // Unbestimmte Angaben sind keine Mengen.
            if ["wenig", "paar", "bisschen", "hauch"].contains(following) { return nil }
        }
        return (value, rest)
    }

    /// Alle Zahlen im Text, auch ausgeschriebene.
    static func allNumbers(in text: String) -> Set<Double> {
        var numbers: Set<Double> = []
        var rest = text[...]
        var previous: Character = " "
        while let character = rest.first {
            if startsNumber(character), let (value, next) = scan(rest) {
                numbers.insert(rounded(value))
                rest = next
                previous = "0"
                continue
            }
            if character.isLetter, !previous.isLetter, let (value, _) = scanWord(rest) {
                numbers.insert(rounded(value))
            }
            previous = character
            rest = rest.dropFirst()
        }
        return numbers
    }

    private static func rounded(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }

    private static func isDigit(_ character: Character) -> Bool { character.isASCII && character.isNumber }

    private static func denominator(_ text: Substring) -> (Double, Substring)? {
        guard let slash = text.first, slash == "/" || slash == "⁄" else { return nil }
        let digits = text.dropFirst().prefix(while: isDigit)
        guard digits.count <= 2, let value = Double(digits) else { return nil }
        return (value, text[digits.endIndex...])
    }

    private static func nextWord(_ text: Substring) -> (String, Substring) {
        let word = text.prefix(while: \.isLetter)
        return (word.lowercased(), text[word.endIndex...])
    }
}
