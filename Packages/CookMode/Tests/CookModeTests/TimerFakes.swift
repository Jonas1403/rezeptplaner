import Foundation
@testable import CookMode

@MainActor
final class FakeClock {
    var now = Date(timeIntervalSinceReferenceDate: 1_000)

    func advance(_ seconds: TimeInterval) {
        now += seconds
    }
}

@MainActor
final class FakeNotifier: TimerNotifying {
    var allows = true
    var authorizationRequests = 0
    /// Nach Lauf-ID.
    var scheduled: [UUID: TimeInterval] = [:]
    /// Läuft, während die Erlaubnis abgefragt wird.
    var duringAuthorization: (() -> Void)?
    var duringSchedule: (() -> Void)?

    func authorization() async -> Bool? {
        authorizationRequests > 0 ? allows : nil
    }

    func requestAuthorization() async -> Bool {
        authorizationRequests += 1
        duringAuthorization?()
        return allows
    }

    func schedule(id: UUID, title: String, after seconds: TimeInterval) async {
        duringSchedule?()
        scheduled[id] = seconds
    }

    func cancel(id: UUID) {
        scheduled[id] = nil
    }
}

@MainActor
final class FakeStorage: TimerStoring {
    var saved: [CookTimer] = []

    func load() -> [CookTimer] { saved }
    func save(_ timers: [CookTimer]) { saved = timers }
}

/// Verhält sich wie der AlarmManager: Pausieren und Fortsetzen scheitern im falschen Zustand.
@MainActor
final class FakeSystem: SystemTimerServing {
    enum Authorization { case notDetermined, authorized, denied }
    struct Failure: Error {}

    var authorization = Authorization.authorized
    var grantsWhenAsked = true
    var authorizationRequests = 0
    var failsToSchedule = false
    /// Der Alarm entsteht trotz Fehler oder taucht in der Liste noch nicht auf.
    var schedulesDespiteFailure = false
    var hidesNewAlarms = false
    var isReadable = true
    var alarms: [UUID: SystemAlarm.Phase] = [:]
    var durations: [UUID: TimeInterval] = [:]
    var duringAuthorization: (() async -> Void)?
    var duringSchedule: (() async -> Void)?
    private let stream = AsyncStream.makeStream(of: Void.self)

    var isDenied: Bool { authorization == .denied }
    var isAuthorized: Bool { authorization == .authorized }

    func requestAuthorization() async -> Bool {
        if authorization == .notDetermined {
            authorizationRequests += 1
            await duringAuthorization?()
            authorization = grantsWhenAsked ? .authorized : .denied
        }
        return isAuthorized
    }

    func schedule(id: UUID, recipeTitle: String, stepNumber: Int, after seconds: TimeInterval) async throws {
        await duringSchedule?()
        durations[id] = seconds
        if !hidesNewAlarms, !failsToSchedule || schedulesDespiteFailure { alarms[id] = .countdown(end: nil) }
        if failsToSchedule { throw Failure() }
    }

    func pause(id: UUID) throws {
        guard case .countdown? = alarms[id] else { throw Failure() }
        alarms[id] = .paused(remaining: nil)
    }

    func resume(id: UUID) throws {
        guard case .paused? = alarms[id] else { throw Failure() }
        alarms[id] = .countdown(end: nil)
    }

    func cancel(id: UUID) throws {
        guard alarms.removeValue(forKey: id) != nil else { throw Failure() }
    }

    func currentAlarms() -> [SystemAlarm]? {
        isReadable ? alarms.map { SystemAlarm(id: $0.key, phase: $0.value) } : nil
    }

    func changes() -> AsyncStream<Void> { stream.stream }

    func reportChange() { stream.continuation.yield() }
}
