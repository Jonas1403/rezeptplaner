import Core
import Foundation

/// Macht aus Textzeilen einzelne Zubereitungsschritte mit Timer.
enum StepText {
    static func step(_ raw: String) -> RecipeStep? {
        let text = removeNumbering(TextCleaner.cleanLine(raw))
        guard text.contains(where: \.isLetter) else { return nil }
        return RecipeStep(text: text, timerSeconds: StepTimer.seconds(in: text))
    }

    static func steps(fromLines rawLines: [String]) -> [RecipeStep] {
        let lines = rawLines.map(TextCleaner.cleanLine)
            .flatMap(splitNumbered)
            .filter { !$0.isEmpty && $0.wholeMatch(of: /schritt\s*\d+\s*:?/.ignoresCase()) == nil }
        let numberedCount = lines.count(where: isNumbered)

        var merged: [String] = []
        for line in lines {
            guard let previous = merged.last else { merged.append(line); continue }
            if previous.hasSuffix("-"), line.first?.isLowercase == true {
                merged[merged.count - 1] = previous.dropLast() + line
            } else if continues(previous, with: line) || (numberedCount >= 2 && isNumbered(merged[0]) && !isNumbered(line)) {
                merged[merged.count - 1] = previous + " " + line
            } else {
                merged.append(line)
            }
        }
        // Lange Absätze sind im Kochmodus unhandlich, deshalb werden sie in Sätze zerlegt.
        if merged.count <= 2 {
            merged = merged.flatMap { paragraph in
                let parts = sentences(in: paragraph)
                return parts.count >= 3 ? parts : [paragraph]
            }
        }
        return merged.compactMap(step)
    }

    static func isNumbered(_ line: String) -> Bool {
        line.prefixMatch(of: /(?:schritt\s*)?\d{1,2}\s*[.):]\s*[^\d\s]/.ignoresCase()) != nil
    }

    private static func removeNumbering(_ line: String) -> String {
        guard isNumbered(line), let match = line.prefixMatch(of: /(?:schritt\s*)?\d{1,2}\s*[.):]\s*/.ignoresCase()) else { return line }
        return String(line[match.range.upperBound...])
    }

    /// "1. Schneiden. 2. Kochen." in einer Zeile
    private static func splitNumbered(_ line: String) -> [String] {
        guard line.prefixMatch(of: /1\s*[.)]\s/) != nil else { return [line] }
        var parts: [String] = []
        var start = line.startIndex
        var expected = 2
        while let match = line[start...].firstMatch(of: /\s(\d{1,2})[.)]\s+(?=[A-ZÄÖÜ])/), Int(match.output.1) == expected {
            parts.append(String(line[start..<match.range.lowerBound]))
            start = line.index(after: match.range.lowerBound)
            expected += 1
        }
        return parts + [String(line[start...])]
    }

    /// Umbrüche mitten im Satz, wie sie bei Texterkennung entstehen.
    private static func continues(_ previous: String, with line: String) -> Bool {
        guard !isNumbered(line) else { return false }
        if previous.hasSuffix(":") || previous.hasSuffix(",") { return true }
        if let last = previous.last, ".!?".contains(last) { return false }
        if line.first?.isLowercase == true { return true }
        let openWords: Set<String> = [
            "und", "oder", "in", "im", "mit", "auf", "bei", "für", "zu", "zum", "zur", "von", "vom", "aus", "ca.", "der", "die", "das", "den",
            "dem", "des", "ein", "eine", "einen", "einem", "einer", "etwas", "alle", "restliche", "restlichen",
        ]
        return previous.split(separator: " ").last.map { openWords.contains($0.lowercased()) } ?? false
    }

    private static func sentences(in text: String) -> [String] {
        let abbreviations: Set<String> = ["ca.", "min.", "std.", "sek.", "bzw.", "evtl.", "ggf.", "z.b.", "b.", "z.", "pck.", "msp.", "gestr.", "geh.", "inkl.", "nr."]
        var result: [String] = []
        var current: [Substring] = []
        let words = text.split(separator: " ")
        for (position, word) in words.enumerated() {
            current.append(word)
            guard let last = word.last, ".!?".contains(last), !abbreviations.contains(word.lowercased()),
                  Int(word.dropLast()) == nil,
                  position + 1 < words.count, words[position + 1].first?.isUppercase == true else { continue }
            result.append(current.joined(separator: " "))
            current = []
        }
        if !current.isEmpty { result.append(current.joined(separator: " ")) }
        return result
    }
}
