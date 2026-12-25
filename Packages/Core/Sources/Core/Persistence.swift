import SwiftData

public enum Persistence {
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([Recipe.self, PlannedMeal.self, ShoppingCheck.self, ManualShoppingItem.self])
        return try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        )
    }
}
