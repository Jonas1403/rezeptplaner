import Foundation

/// Alles, was beim Import schiefgehen kann, mit Texten, die direkt angezeigt werden können.
public enum ImportError: LocalizedError, Equatable, Sendable {
    case emptyInput
    case unsupportedLink
    case instagramLink
    case offline
    case timeout
    case connectionFailed
    case pageNotFound
    case accessDenied
    case serverError(Int)
    case tooLarge
    case notAWebPage
    case noRecipeOnPage
    case noRecipeInText
    case unreadableImage
    case noTextInImage

    public var errorDescription: String? {
        switch self {
        case .emptyInput: "Es gibt noch nichts zu importieren."
        case .unsupportedLink: "Dieser Link lässt sich nicht öffnen."
        case .instagramLink: "Instagram-Beiträge lassen sich nicht über den Link laden."
        case .offline: "Du bist offline."
        case .timeout: "Die Seite antwortet nicht."
        case .connectionFailed: "Die Seite ist nicht erreichbar."
        case .pageNotFound: "Diese Seite gibt es nicht."
        case .accessDenied: "Die Seite erlaubt keinen automatischen Abruf."
        case .serverError(let status): "Die Seite meldet einen Fehler (\(status))."
        case .tooLarge: "Die Seite ist zu groß."
        case .notAWebPage: "Der Link führt nicht zu einer Webseite."
        case .noRecipeOnPage: "Auf dieser Seite wurde kein Rezept erkannt."
        case .noRecipeInText: "In diesem Text wurde kein Rezept erkannt."
        case .unreadableImage: "Das Bild lässt sich nicht öffnen."
        case .noTextInImage: "Auf dem Bild wurde kein Text erkannt."
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .emptyInput:
            "Füge einen Link oder einen Rezepttext ein oder wähle einen Screenshot aus."
        case .unsupportedLink:
            "Verwende einen vollständigen Link, der mit https:// beginnt."
        case .instagramLink:
            "Kopiere den Text des Beitrags und füge ihn hier ein, oder wähle einen Screenshot aus."
        case .offline:
            "Stelle eine Internetverbindung her und versuche es erneut. Texte und Screenshots kannst du auch offline importieren."
        case .timeout, .connectionFailed, .serverError:
            "Versuche es später erneut oder füge den Rezepttext ein."
        case .pageNotFound:
            "Prüfe, ob der Link vollständig ist."
        case .accessDenied, .tooLarge, .noRecipeOnPage:
            "Kopiere Zutaten und Zubereitung von der Seite und füge sie als Text ein."
        case .notAWebPage:
            "Verwende den Link zur Rezeptseite oder füge den Rezepttext ein."
        case .noRecipeInText:
            "Achte darauf, dass Zutaten mit Mengen und die Zubereitung enthalten sind, am besten jeweils in eigenen Zeilen."
        case .unreadableImage:
            "Wähle ein anderes Bild aus."
        case .noTextInImage:
            "Verwende einen scharfen Screenshot, auf dem Zutaten und Zubereitung gut lesbar sind."
        }
    }
}
