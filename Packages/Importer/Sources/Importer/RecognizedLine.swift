import Foundation

/// Erkannte Textzeile mit normierter Position, Ursprung unten links wie bei Vision.
struct RecognizedLine: Sendable, Equatable {
    var text: String
    var frame: CGRect

    /// Setzt die Zeilen von oben nach unten zusammen. Steht die Menge in einer eigenen Spalte, gehört sie zur Zutat daneben.
    static func joinedText(_ lines: [RecognizedLine]) -> String {
        var rows: [[RecognizedLine]] = []
        for line in lines.sorted(by: { $0.frame.midY > $1.frame.midY }) {
            if let first = rows.last?.first, abs(first.frame.midY - line.frame.midY) < min(first.frame.height, line.frame.height) / 2 {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        return rows.map { row in
            let sorted = row.sorted { $0.frame.minX < $1.frame.minX }.map(\.text)
            return sorted.joined(separator: sorted.contains(where: isAmountOnly) ? " " : "\n")
        }.joined(separator: "\n")
    }

    private static func isAmountOnly(_ text: String) -> Bool {
        text.count <= 12 && text.first.map(NumberScanner.startsNumber) == true
            && text.wholeMatch(of: /[\d\s.,\/½¼¾⅓⅔–-]+\p{L}{0,8}\.?/) != nil
    }
}
