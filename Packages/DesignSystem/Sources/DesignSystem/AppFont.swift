import SwiftUI

/// Schriften, ausschließlich auf Basis der System-Text-Styles. Alle skalieren mit Dynamic Type.
public enum AppFont {
    /// Rezepttitel in der Detailansicht.
    public static let screenTitle = Font.system(.title, design: .rounded, weight: .bold)
    /// Überschrift eines Abschnitts, z. B. „Zutaten“.
    public static let sectionTitle = Font.system(.title3, design: .rounded, weight: .semibold)
    /// Titel einer Karte oder Zeile.
    public static let cardTitle = Font.headline
    public static let body = Font.body
    /// Untertitel und Metadaten.
    public static let metadata = Font.subheadline
    /// Schritttext im Kochmodus, aus Entfernung lesbar.
    public static let cookingStep = Font.title2
    /// Ziffern des Timers. `TimerDisplay` vergrößert sie zusätzlich.
    public static let timer = Font.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit()
}
