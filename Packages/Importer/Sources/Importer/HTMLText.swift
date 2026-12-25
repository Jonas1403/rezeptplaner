import Foundation

/// Wandelt HTML-Schnipsel in Text um. Absätze, Listenpunkte und Umbrüche werden zu Zeilen.
enum HTMLText {
    static func plain(_ html: String) -> String {
        // Manche Seiten kodieren doppelt ("&amp;frac12;"), und Tags können selbst kodiert sein.
        let text = stripTags(decodeEntities(decodeEntities(stripTags(html))))
        return text.split(whereSeparator: \.isNewline)
            .map { TextCleaner.collapseSpaces(String($0)) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private static func stripTags(_ html: String) -> String {
        guard html.contains("<") else { return html }
        return html
            .replacing(/<\s*(?:br|\/p|\/li|\/div|\/h[1-6])(?:\s[^>]*)?\/?>/.ignoresCase(), with: "\n")
            .replacing(/<\/?[A-Za-z!][^>]*>/, with: "")
    }

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        return text.replacing(/&(#[xX][0-9A-Fa-f]{1,6}|#[0-9]{1,7}|[A-Za-z][A-Za-z0-9]{1,7});/) { match in
            let entity = match.output.1
            guard entity.hasPrefix("#") else { return named[String(entity)] ?? String(match.output.0) }
            let digits = entity.dropFirst()
            let code = digits.first?.lowercased() == "x" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            return code.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? ""
        }
    }

    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "thinsp": " ", "ensp": " ", "emsp": " ", "shy": "",
        "zwnj": "", "zwj": "", "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö", "Uuml": "Ü", "szlig": "ß",
        "eacute": "é", "Eacute": "É", "egrave": "è", "ecirc": "ê", "agrave": "à", "aacute": "á", "acirc": "â", "ccedil": "ç", "ntilde": "ñ",
        "iacute": "í", "icirc": "î", "oacute": "ó", "ocirc": "ô", "uacute": "ú", "ugrave": "ù", "ucirc": "û",
        "deg": "°", "frac12": "½", "frac14": "¼", "frac34": "¾", "frasl": "/", "times": "×", "middot": "·", "bull": "•",
        "ndash": "–", "mdash": "—", "hellip": "…", "lsquo": "‘", "rsquo": "’", "sbquo": "‚", "ldquo": "“", "rdquo": "”", "bdquo": "„",
        "laquo": "«", "raquo": "»", "euro": "€", "reg": "®", "copy": "©", "trade": "™",
    ]
}
