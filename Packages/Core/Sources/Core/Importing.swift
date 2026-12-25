import Foundation

public enum ImportSource: Sendable {
    case url(URL)
    case text(String, sourceURL: URL?)
    case image(Data)
}

public protocol RecipeImporting: Sendable {
    func importRecipe(from source: ImportSource) async throws -> RecipeDraft
}

public struct PendingImport: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var url: URL?
    public var text: String?

    public init(id: UUID = UUID(), url: URL? = nil, text: String? = nil) {
        self.id = id
        self.url = url
        self.text = text
    }
}

/// Übergabe von der Share Extension an die App über die App-Group. Mehrere Imports warten in Reihenfolge.
public enum PendingImportStore {
    private static let suite = "group.com.jonasknaup.rezeptplaner"
    private static let key = "pendingImports"

    /// `false`, wenn nichts gespeichert werden konnte, zum Beispiel ohne App-Group.
    @discardableResult
    public static func save(_ item: PendingImport) -> Bool {
        // Ohne Container-Zugriff liefert UserDefaults trotzdem ein Objekt, schreibt aber ins Leere.
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suite) != nil,
              let defaults = UserDefaults(suiteName: suite) else { return false }
        return save(item, in: defaults)
    }

    public static func take() -> PendingImport? {
        UserDefaults(suiteName: suite).flatMap(take(from:))
    }

    static func save(_ item: PendingImport, in defaults: UserDefaults) -> Bool {
        guard let data = try? JSONEncoder().encode(items(in: defaults) + [item]) else { return false }
        defaults.set(data, forKey: key)
        return true
    }

    static func take(from defaults: UserDefaults) -> PendingImport? {
        var waiting = items(in: defaults)
        guard !waiting.isEmpty else { return nil }
        let first = waiting.removeFirst()
        if waiting.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(try? JSONEncoder().encode(waiting), forKey: key)
        }
        return first
    }

    private static func items(in defaults: UserDefaults) -> [PendingImport] {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([PendingImport].self, from: $0) } ?? []
    }
}
