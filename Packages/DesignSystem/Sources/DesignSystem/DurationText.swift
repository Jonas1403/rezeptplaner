import Foundation

/// Deutsche Darstellung von Zeitdauern in Sekunden. Negative Werte gelten als 0.
public enum DurationText {
    /// Ziffern: „4:05“, ab einer Stunde „1:04:05“.
    public static func clock(seconds: Int) -> String {
        let (hours, minutes, rest) = split(seconds)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%d:%02d", minutes, rest)
    }

    /// Ausgeschrieben, z. B. für VoiceOver: „4 Minuten, 5 Sekunden“.
    public static func spoken(seconds: Int) -> String {
        let (hours, minutes, rest) = split(seconds)
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 Stunde" : "\(hours) Stunden") }
        if minutes > 0 { parts.append(minutes == 1 ? "1 Minute" : "\(minutes) Minuten") }
        if rest > 0 || parts.isEmpty { parts.append(rest == 1 ? "1 Sekunde" : "\(rest) Sekunden") }
        return parts.joined(separator: ", ")
    }

    private static func split(_ seconds: Int) -> (hours: Int, minutes: Int, seconds: Int) {
        let total = max(0, seconds)
        return (total / 3600, total % 3600 / 60, total % 60)
    }
}
