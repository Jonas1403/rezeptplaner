import Foundation
import Testing
@testable import CookMode

@MainActor
private final class FakeNotifier: TimerNotifying {
    var allows = true
    var authorizationRequests = 0
    var scheduled: [UUID: TimeInterval] = [:]
    /// Läuft, während die Erlaubnis abgefragt wird.
    var duringAuthorization: (() -> Void)?

    func requestAuthorization() async -> Bool {
        authorizationRequests += 1
        duringAuthorization?()
        return allows
    }

    func schedule(id: UUID, title: String, after seconds: TimeInterval) async {
        scheduled[id] = seconds
    }

    func cancel(id: UUID) {
        scheduled[id] = nil
    }
}

@MainActor
private final class FakeClock {
    var now = Date(timeIntervalSinceReferenceDate: 1_000)

    func advance(_ seconds: TimeInterval) {
        now += seconds
    }
}

@MainActor
struct CookTimerTests {
    private let notifier = FakeNotifier()
    private let clock = FakeClock()
    private let store: CookTimerStore
    private let id = UUID()

    init() {
        let clock = self.clock
        store = CookTimerStore(notifier: notifier, now: { clock.now })
    }

    private var remaining: Int? {
        store.timer(for: id)?.remainingSeconds(at: clock.now)
    }

    @Test func asksForPermissionOnlyWhenTheFirstTimerStarts() async {
        #expect(notifier.authorizationRequests == 0)
        #expect(store.notificationsAllowed == nil)
        await store.start(id: id, title: "Kochen", seconds: 60)
        await store.start(id: UUID(), title: "Reis", seconds: 60)
        #expect(notifier.authorizationRequests == 1)
        #expect(store.notificationsAllowed == true)
    }

    @Test func staysCorrectAfterBackground() async {
        await store.start(id: id, title: "Kochen", seconds: 60)
        #expect(notifier.scheduled[id] == 60)
        clock.advance(45.5)
        #expect(remaining == 15)
        clock.advance(100)
        #expect(remaining == 0)
        #expect(store.timer(for: id)?.isFinished(at: clock.now) == true)
    }

    @Test func pauseAndResumeKeepRemainingTime() async {
        await store.start(id: id, title: "Kochen", seconds: 60)
        clock.advance(20)
        store.pause(id: id)
        #expect(notifier.scheduled[id] == nil)
        clock.advance(500)
        #expect(remaining == 40)
        await store.resume(id: id)
        #expect(notifier.scheduled[id] == 40)
        clock.advance(39)
        #expect(remaining == 1)
    }

    @Test func timersRunIndependently() async {
        let other = UUID()
        await store.start(id: id, title: "Kochen", seconds: 60)
        await store.start(id: other, title: "Reis", seconds: 600)
        clock.advance(10)
        store.cancel(id: id)
        #expect(store.timers.map(\.id) == [other])
        #expect(notifier.scheduled[id] == nil)
        #expect(store.timer(for: other)?.remainingSeconds(at: clock.now) == 590)
    }

    @Test func startIgnoresRunningTimerButRestartsFinishedOne() async {
        await store.start(id: id, title: "Kochen", seconds: 60)
        clock.advance(30)
        await store.start(id: id, title: "Kochen", seconds: 60)
        #expect(remaining == 30)
        clock.advance(30)
        store.pause(id: id)
        #expect(store.timer(for: id)?.isFinished(at: clock.now) == true)
        await store.start(id: id, title: "Kochen", seconds: 60)
        #expect(remaining == 60)
        #expect(store.timers.count == 1)
    }

    @Test func runsWithoutPermission() async {
        notifier.allows = false
        await store.start(id: id, title: "Kochen", seconds: 60)
        #expect(remaining == 60)
        #expect(store.notificationsAllowed == false)
        #expect(notifier.scheduled.isEmpty)
    }

    @Test func schedulesRunningTimersOncePermissionIsGranted() async {
        notifier.allows = false
        await store.start(id: id, title: "Kochen", seconds: 60)
        clock.advance(10)
        notifier.allows = true
        await store.retryNotifications()
        #expect(store.notificationsAllowed == true)
        #expect(notifier.scheduled[id] == 50)
    }

    @Test func removesOnlyFinishedTimersOfTheRecipe() async {
        let running = UUID()
        let otherRecipe = UUID()
        await store.start(id: id, title: "Kochen", seconds: 60)
        await store.start(id: running, title: "Reis", seconds: 600)
        await store.start(id: otherRecipe, title: "Brot", seconds: 60)
        clock.advance(60)
        store.removeFinished(among: [id, running])
        #expect(store.timers.map(\.id) == [running, otherRecipe])
    }

    @Test func screenshotTimerNeverAsksForPermission() async {
        store.placeForScreenshot(id: id, title: "Kochen", seconds: 100, state: .running)
        #expect(remaining == 70)
        store.placeForScreenshot(id: id, title: "Kochen", seconds: 100, state: .paused)
        #expect(store.timer(for: id)?.state == .paused(remaining: 70))
        store.placeForScreenshot(id: id, title: "Kochen", seconds: 100, state: .finished)
        #expect(store.timer(for: id)?.isFinished(at: clock.now) == true)
        await store.retryNotifications()
        #expect(notifier.authorizationRequests == 0)
        #expect(notifier.scheduled.isEmpty)
    }

    @Test func pausingDuringPermissionRequestSchedulesNothing() async {
        notifier.duringAuthorization = { [store, id] in store.pause(id: id) }
        await store.start(id: id, title: "Kochen", seconds: 60)
        #expect(notifier.scheduled.isEmpty)
        #expect(remaining == 60)
    }

    @Test func ignoresInvalidDuration() async {
        await store.start(id: id, title: "Kochen", seconds: 0)
        #expect(store.timers.isEmpty)
        #expect(notifier.authorizationRequests == 0)
    }
}
