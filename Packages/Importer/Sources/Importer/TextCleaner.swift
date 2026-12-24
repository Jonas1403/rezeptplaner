import Foundation

/// Entfernt Emojis, Aufzählungszeichen und überflüssige Leerzeichen.
enum TextCleaner {
    private static let bullets: Set<Character> = [
        "-", "–", "—", "•", "*", "·", "▪", "▫", "◦", "‣", "○", "●", "☐", "☑", "✓", "✔", "✗", "►", "▶", "▢", "□", "■", ">", "→", "➡", "|",
    ]

    static func cleanLine(_ raw: String) -> String {
        var line = collapseSpaces(removeEmoji(raw))[...]
        while let first = line.first, bullets.contains(first) || first == " " { line = line.dropFirst() }
        return String(line).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func collapseSpaces(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace || $0 == "\u{2800}" }).joined(separator: " ")
    }

    /// Ziffern-Emojis werden zu Nummerierungen, alle anderen Emojis entfallen.
    static func removeEmoji(_ text: String) -> String {
        var result = ""
        for character in text {
            let scalars = character.unicodeScalars
            if scalars.contains("\u{20E3}") {
                if let digit = scalars.first, digit.properties.numericType != nil { result += "\(digit). " }
            } else if character == "🔟" {
                result += "10. "
            } else if let first = scalars.first, first.properties.isEmoji, first.value > 0x2100,
                      first.properties.isEmojiPresentation || first.value > 0x238C || scalars.contains("\u{FE0F}") {
                result += " "
            } else {
                for scalar in scalars where !isInvisible(scalar) { result.unicodeScalars.append(scalar) }
            }
        }
        return result
    }

    private static func isInvisible(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0xAD, 0x200B...0x200F, 0x2060, 0xFE0E, 0xFE0F, 0xFEFF: true
        default: false
        }
    }
}
