import Foundation

/// Merkt sich die Timer über das Ende der App hinaus.
@MainActor
protocol TimerStoring {
    func load() -> [CookTimer]
    func save(_ timers: [CookTimer])
}

struct DefaultsTimerStorage: TimerStoring {
    private static let key = "cookTimers"
    var defaults = UserDefaults.standard

    func load() -> [CookTimer] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([CookTimer].self, from: data)) ?? []
    }

    func save(_ timers: [CookTimer]) {
        guard let data = try? JSONEncoder().encode(timers) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

/// Für Demo- und Screenshot-Betrieb.
struct NoTimerStorage: TimerStoring {
    func load() -> [CookTimer] { [] }
    func save(_ timers: [CookTimer]) {}
}
