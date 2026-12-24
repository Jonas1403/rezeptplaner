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

/// Übergabe von der Share Extension an die App über die App-Group.
public enum PendingImportStore {
    private static let suite = "group.com.jonasknaup.rezeptplaner"
    private static let key = "pendingImport"

    public static func save(_ item: PendingImport) {
        guard let data = try? JSONEncoder().encode(item) else { return }
        UserDefaults(suiteName: suite)?.set(data, forKey: key)
    }

    public static func take() -> PendingImport? {
        guard let defaults = UserDefaults(suiteName: suite),
              let data = defaults.data(forKey: key) else { return nil }
        defaults.removeObject(forKey: key)
        return try? JSONDecoder().decode(PendingImport.self, from: data)
    }
}
