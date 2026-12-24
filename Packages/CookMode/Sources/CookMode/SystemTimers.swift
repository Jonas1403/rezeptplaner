import Foundation

/// Stand eines Alarms im System. Zeiten fehlen, solange die Live-Aktivität sie noch nicht geliefert hat.
struct SystemAlarm: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        /// `since`: Beginn oder letztes Fortsetzen.
        case countdown(end: Date?, since: Date? = nil)
        case paused(remaining: TimeInterval?)
        case alerting
    }

    let id: UUID
    let phase: Phase
}

/// Timer, die das System unabhängig von der App führt. Die ID gehört zu genau einem Lauf.
@MainActor
protocol SystemTimerServing {
    /// `true` nur, wenn der Nutzer Alarme ausdrücklich abgelehnt hat. Fragt nicht nach.
    var isDenied: Bool { get }
    /// `true`, wenn Alarme schon erlaubt sind. Fragt nicht nach.
    var isAuthorized: Bool { get }
    /// Fragt nur, wenn noch keine Entscheidung gefallen ist.
    func requestAuthorization() async -> Bool
    func schedule(id: UUID, recipeTitle: String, stepNumber: Int, after seconds: TimeInterval) async throws
    func pause(id: UUID) throws
    func resume(id: UUID) throws
    /// Bricht ab oder beendet das Klingeln.
    func cancel(id: UUID) throws
    /// Aktueller Stand aller Alarme der App, `nil`, wenn er nicht zu ermitteln ist.
    func currentAlarms() -> [SystemAlarm]?
    /// Meldet nur, dass sich etwas geändert hat. Den Stand liefert immer `currentAlarms()`, so wirkt keine veraltete Meldung nach.
    func changes() -> AsyncStream<Void>
}

/// Für Demo- und Screenshot-Betrieb: fragt nichts, plant nichts, weiß nichts.
struct InertSystemTimers: SystemTimerServing {
    var isDenied: Bool { false }
    var isAuthorized: Bool { true }
    func requestAuthorization() async -> Bool { true }
    func schedule(id: UUID, recipeTitle: String, stepNumber: Int, after seconds: TimeInterval) async throws {}
    func pause(id: UUID) throws {}
    func resume(id: UUID) throws {}
    func cancel(id: UUID) throws {}
    func currentAlarms() -> [SystemAlarm]? { nil }
    func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}
