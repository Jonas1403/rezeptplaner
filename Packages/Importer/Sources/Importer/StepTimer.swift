import Foundation

/// Liest Zeiten aus Schritttexten. Bei Bereichen gilt der untere Wert, damit man rechtzeitig nachsieht.
enum StepTimer {
    /// Erste genannte Zeit im Text, zum Beispiel 900 bei "15 Minuten kochen".
    static func seconds(in text: String) -> Int? {
        let pattern = /(?:^|[^\p{L}\d,.\/])(\d+\s+\d+\/\d+|\d+\/\d+|\d+\s*[½¼¾⅓⅔]|[½¼¾⅓⅔]|\d+(?:[.,]\d+)?|(?:einer?\s+)?halben?|eineinhalb|anderthalb|zweieinhalb|einer?|zwei|drei|vier|fünf|zehn)(?:\s*(?:-|–|—|bis(?:\s+zu)?)\s*(?:\d+(?:[.,\/]\d+)?\s*[½¼¾]?|[½¼¾]|zwei|drei|vier|fünf|zehn))?\s*(stunden?|std|h|minuten?|min|sekunden?|sek)(?!\p{L})/
            .ignoresCase()
        guard let match = text.firstMatch(of: pattern) else { return nil }
        let number = match.output.1
        guard let value = NumberScanner.scan(number)?.value ?? NumberScanner.scanWord(number + " ")?.value else { return nil }

        let unit = match.output.2.lowercased()
        var seconds: Double
        if unit == "h" || unit.hasPrefix("st") {
            seconds = value * 3600
            let rest = text[match.range.upperBound...]
            if let minutes = rest.prefixMatch(of: /\.?\s*(?:und\s+)?(\d{1,2})\s*min/.ignoresCase()) {
                seconds += (Double(minutes.output.1) ?? 0) * 60
            }
        } else {
            seconds = unit.hasPrefix("m") ? value * 60 : value
        }
        let result = Int(seconds.rounded())
        return (1...86_400).contains(result) ? result : nil
    }

    /// ISO-8601-Dauer aus Webseiten, zum Beispiel "PT1H30M".
    static func seconds(iso8601 text: String) -> Int? {
        let pattern = /P(?:(\d+)D)?(?:T(?:(\d+(?:[.,]\d+)?)H)?(?:(\d+(?:[.,]\d+)?)M)?(?:(\d+(?:[.,]\d+)?)S)?)?/.ignoresCase()
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: pattern) else { return nil }
        func number(_ part: Substring?) -> Double {
            part.flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) } ?? 0
        }
        let (_, days, hours, minutes, seconds) = match.output
        let total = number(days) * 86_400 + number(hours) * 3600 + number(minutes) * 60 + number(seconds)
        return total > 0 && total < 1_000_000_000 ? Int(total.rounded()) : nil
    }
}
