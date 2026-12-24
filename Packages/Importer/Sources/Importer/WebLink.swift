import Foundation

enum WebLink {
    static func isInstagram(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return ["instagram.com", "instagr.am", "ig.me"].contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    /// Nur Webadressen, http wird auf https gehoben, weil iOS unverschlüsselte Verbindungen blockiert.
    static func normalized(_ url: URL) -> URL? {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme), url.host()?.isEmpty == false,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return nil }
        components.scheme = "https"
        if components.port == 80 { components.port = nil }
        return components.url
    }

    /// Trennt Links vom übrigen Text.
    static func split(_ text: String) -> (links: [URL], text: String) {
        let pattern = /(?:https?:\/\/|www\.)[^\s<>"„“]+/.ignoresCase()
        let links = text.matches(of: pattern).compactMap { match -> URL? in
            let address = match.output.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)]}'’"))
            return URL(string: address.lowercased().hasPrefix("www.") ? "https://\(address)" : address).flatMap(normalized)
        }
        return (links, text.replacing(pattern, with: "").trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
