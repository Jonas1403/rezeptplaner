import Foundation
import Testing
@testable import CookMode

/// Timer als Systemalarm: Abgleich, Rückfall, Wiederherstellung und überholte Planungen.
@MainActor
struct SystemTimerTests {
    private let system = FakeSystem()
    private let notifier = FakeNotifier()
    private let storage = FakeStorage()
    private let clock = FakeClock()
    private let store: CookTimerStore
    private let id = UUID()

    init() {
        let clock = self.clock
        store = CookTimerStore(system: system, notifier: notifier, storage: storage, now: { clock.now })
    }

    private var timer: CookTimer? { store.timer(for: id) }
    private var run: UUID { timer?.runID ?? UUID() }

    /// Die App startet neu, System und Speicher bleiben.
    private func relaunch() -> CookTimerStore {
        let clock = self.clock
        let store = CookTimerStore(system: system, notifier: notifier, storage: storage, now: { clock.now })
        store.activate()
        return store
    }

    private func start(_ seconds: Int = 60) async {
        await store.start(id: id, recipeTitle: "Suppe", stepNumber: 1, seconds: seconds)
    }

    /// Wartet auf Tasks des Stores.
    private func settle(until condition: () -> Bool) async {
        for _ in 0..<1_000 where !condition() { await Task.yield() }
        #expect(condition())
    }

    // MARK: Bedienung

    @Test func plansAlarmAndNoNotification() async {
        await start()
        #expect(system.durations[run] == 60)
        #expect(timer?.delivery == .alarm)
        #expect(notifier.scheduled.isEmpty)
        #expect(notifier.authorizationRequests == 0)
        #expect(timer.map(store.hint) == .some(nil))
        #expect(storage.saved == store.timers)
    }

    @Test func pauseResumeAndCancelReachTheSystem() async {
        await start()
        let first = run
        clock.advance(20)
        store.pause(id: id)
        #expect(system.alarms[first] == .paused(remaining: nil))
        #expect(timer?.state == .paused(remaining: 40))
        clock.advance(100)
        await store.resume(id: id)
        #expect(system.alarms[first] == .countdown(end: nil))
        #expect(timer?.end == clock.now + 40)
        store.cancel(id: id)
        #expect(system.alarms.isEmpty)
        #expect(storage.saved.isEmpty)
    }

    @Test func everyRunGetsItsOwnAlarm() async {
        await start()
        let first = run
        clock.advance(60)
        await start()
        #expect(run != first)
        #expect(Set(system.alarms.keys) == [run])
    }

    @Test func leavingTheScreenKeepsRingingAlarm() async {
        await start()
        clock.advance(60)
        system.alarms[run] = .alerting
        store.removeFinished(among: [id])
        #expect(system.alarms[run] == .alerting)
    }

    // MARK: Änderungen von außen

    @Test func followsPauseAndResumeFromTheLockScreen() async {
        await start()
        clock.advance(10)
        system.alarms[run] = .paused(remaining: 48)
        await store.refresh()
        #expect(timer?.state == .paused(remaining: 48))
        let end = clock.now + 47
        system.alarms[run] = .countdown(end: end)
        await store.refresh()
        #expect(timer?.state == .running(end: end))
    }

    @Test func estimatesUntilTheSystemReportsTimes() async {
        await start()
        clock.advance(10)
        system.alarms[run] = .paused(remaining: nil)
        await store.refresh()
        #expect(timer?.state == .paused(remaining: 50))
        clock.advance(5)
        system.alarms[run] = .countdown(end: nil)
        await store.refresh()
        #expect(timer?.end == clock.now + 50)
    }

    @Test func observedChangesArriveWithoutRefresh() async {
        store.activate()
        await start()
        await store.refresh()
        system.alarms = [:]
        system.reportChange()
        await settle { store.timers.isEmpty }
    }

    @Test func ringingAlarmIsFinishedAndDisappearsWhenStopped() async {
        await start()
        clock.advance(59.9)
        system.alarms[run] = .alerting
        await store.refresh()
        #expect(timer?.isFinished(at: clock.now) == true)
        system.alarms = [:]
        await store.refresh()
        #expect(timer == nil)
        #expect(storage.saved.isEmpty)
    }

    @Test func failedPauseAdoptsTheSystemState() async {
        await start()
        await store.refresh()
        system.alarms = [:]
        store.pause(id: id)
        #expect(timer == nil)
    }

    @Test func unreadableSystemChangesNothing() async {
        await start()
        clock.advance(10)
        system.isReadable = false
        await store.refresh()
        #expect(timer?.delivery == .alarm)
        #expect(timer?.end == clock.now + 50)
    }

    // MARK: Rückfall

    @Test func deniedAlarmsFallBackToNotification() async {
        system.authorization = .notDetermined
        system.grantsWhenAsked = false
        await start()
        #expect(system.durations.isEmpty)
        #expect(notifier.scheduled == [run: 60])
        #expect(timer.flatMap(store.hint) == .alarmsDenied(notifies: true))
    }

    @Test func failedPlanningFallsBackWithoutLeavingAnAlarm() async {
        system.failsToSchedule = true
        system.schedulesDespiteFailure = true
        await start()
        #expect(system.alarms.isEmpty)
        #expect(notifier.scheduled == [run: 60])
        #expect(timer.flatMap(store.hint) == .alarmFailed(notifies: true))
    }

    @Test func hintIsHonestWhenNothingCanNotify() async {
        system.authorization = .denied
        notifier.allows = false
        await start()
        #expect(timer.flatMap(store.hint) == .alarmsDenied(notifies: false))
        system.authorization = .authorized
        system.failsToSchedule = true
        await store.refresh()
        #expect(timer.flatMap(store.hint) == .alarmFailed(notifies: false))
    }

    @Test func movesToAlarmOnceAllowed() async {
        system.authorization = .denied
        await start()
        clock.advance(10)
        system.authorization = .authorized
        await store.refresh()
        #expect(timer?.delivery == .alarm)
        #expect(system.durations[run] == 50)
        #expect(notifier.scheduled.isEmpty)
    }

    @Test func movesToNotificationWhenPermissionIsRevoked() async {
        _ = await notifier.requestAuthorization()
        await start()
        clock.advance(10)
        system.authorization = .denied
        await store.refresh()
        #expect(system.alarms.isEmpty)
        #expect(notifier.scheduled == [run: 50])
    }

    @Test func noticesRevokedNotifications() async {
        system.authorization = .denied
        await start(600)
        notifier.allows = false
        await store.refresh()
        #expect(timer.flatMap(store.hint) == .alarmsDenied(notifies: false))
        #expect(notifier.scheduled.isEmpty)
        let other = UUID()
        await store.start(id: other, recipeTitle: "Reis", stepNumber: 1, seconds: 600)
        #expect(store.timer(for: other).flatMap(store.hint) == .alarmsDenied(notifies: false))
        notifier.allows = true
        await store.refresh()
        #expect(notifier.scheduled.count == 2)
    }

    @Test func hintSurvivesSuccessOfAnotherTimer() async {
        notifier.allows = false
        system.failsToSchedule = true
        await start(600)
        system.failsToSchedule = false
        await store.start(id: UUID(), recipeTitle: "Reis", stepNumber: 1, seconds: 600)
        #expect(timer.flatMap(store.hint) == .alarmFailed(notifies: false))
    }

    @Test func refreshNeverAsks() async {
        await start(600)
        system.authorization = .denied
        await store.refresh()
        #expect(timer?.delivery == CookTimer.Delivery.none)
        #expect(timer.flatMap(store.hint) == .alarmsDenied(notifies: false))
        system.authorization = .notDetermined
        await store.refresh()
        #expect(system.authorizationRequests == 0)
        #expect(notifier.authorizationRequests == 0)
    }

    // MARK: Nachhinkende und fehlende Zeiten

    @Test func ignoresTimesFromBeforeTheLastResume() async {
        await start(600)
        let started = clock.now
        store.pause(id: id)
        clock.advance(3)
        await store.resume(id: id)
        system.alarms[run] = .countdown(end: started + 600, since: started)
        await store.refresh()
        #expect(timer?.remainingSeconds(at: clock.now) == 600)
        system.alarms[run] = .countdown(end: clock.now + 599, since: clock.now)
        await store.refresh()
        #expect(timer?.remainingSeconds(at: clock.now) == 599)
    }

    @Test func pauseWhileAppWasClosedIsMarkedAsEstimateAndCorrected() async throws {
        await start(600)
        try system.pause(id: run)
        clock.advance(900)
        let restored = relaunch()
        #expect(restored.timer(for: id)?.isEstimated == true)
        #expect(restored.timer(for: id)?.isFinished(at: clock.now) == false)
        await restored.resume(id: id)
        #expect(restored.timer(for: id)?.isEstimated == true)
        #expect(restored.timer(for: id)?.isFinished(at: clock.now) == false)
        system.alarms[run] = .countdown(end: clock.now + 580, since: clock.now)
        await restored.refresh()
        #expect(restored.timer(for: id)?.isEstimated == false)
        #expect(restored.timer(for: id)?.remainingSeconds(at: clock.now) == 580)
    }

    // MARK: Neustart der App

    @Test func restoresRunningAndPausedTimers() async {
        let other = UUID()
        await start()
        await store.start(id: other, recipeTitle: "Suppe", stepNumber: 2, seconds: 600)
        store.pause(id: other)
        clock.advance(30)
        let restored = relaunch()
        #expect(restored.timer(for: id)?.remainingSeconds(at: clock.now) == 30)
        #expect(restored.timer(for: other)?.state == .paused(remaining: 600))
        #expect(system.alarms.count == 2)
    }

    @Test func dropsTimersTheSystemNoLongerKnows() async {
        await start()
        system.alarms = [:]
        #expect(relaunch().timers.isEmpty)
        #expect(storage.saved.isEmpty)
    }

    @Test func cancelsOrphanedAlarms() async {
        await start()
        let orphan = UUID()
        system.alarms[orphan] = .countdown(end: nil)
        #expect(relaunch().timers.count == 1)
        #expect(system.alarms[orphan] == nil)
        #expect(system.alarms.count == 1)
    }

    @Test func adoptsAlarmWhenAppEndedWhilePlanning() async {
        await start()
        storage.saved[0].delivery = .pending
        #expect(relaunch().timer(for: id)?.delivery == .alarm)
    }

    @Test func plansAgainWhenAppEndedBeforePlanning() async {
        await start()
        storage.saved[0].delivery = .pending
        system.alarms = [:]
        clock.advance(10)
        let restored = relaunch()
        await settle { restored.timer(for: id)?.delivery == .alarm }
        #expect(system.alarms.count == 1)
        #expect(restored.timer(for: id).flatMap { system.durations[$0.runID] } == 50)
    }

    @Test func forgetsLongFinishedFallbackTimers() async {
        system.authorization = .denied
        await start()
        clock.advance(120)
        #expect(relaunch().timers.count == 1)
        clock.advance(4_000)
        #expect(relaunch().timers.isEmpty)
    }

    @Test(arguments: [true, false])
    func forgetsLongPausedTimers(usesAlarm: Bool) async {
        system.authorization = usesAlarm ? .authorized : .denied
        await start(600)
        store.pause(id: id)
        clock.advance(3_600)
        #expect(relaunch().timers.count == 1)
        clock.advance(24 * 3_600)
        #expect(relaunch().timers.isEmpty)
        #expect(system.alarms.isEmpty)
    }

    @Test func storageSurvivesEncoding() async throws {
        await start()
        store.pause(id: id)
        let data = try JSONEncoder().encode(store.timers)
        #expect(try JSONDecoder().decode([CookTimer].self, from: data) == store.timers)
    }

    // MARK: Überholte Planungen

    @Test func cancellingWhilePlanningLeavesNoAlarm() async {
        system.duringSchedule = { [store, id] in store.cancel(id: id) }
        await start()
        #expect(store.timers.isEmpty)
        #expect(system.alarms.isEmpty)
        #expect(notifier.scheduled.isEmpty)
    }

    @Test func cancellingDuringPermissionRequestPlansNothing() async {
        system.authorization = .notDetermined
        system.duringAuthorization = { [store, id] in store.cancel(id: id) }
        await start()
        #expect(system.durations.isEmpty)
        #expect(notifier.authorizationRequests == 0)
    }

    @Test func pausingWhilePlanningLeavesNoAlarm() async {
        system.duringSchedule = { [store, id] in store.pause(id: id) }
        await start()
        #expect(system.alarms.isEmpty)
        #expect(timer?.state == .paused(remaining: 60))
        system.duringSchedule = nil
        await store.resume(id: id)
        #expect(Set(system.alarms.keys) == [run])
    }

    @Test func doubleTapStartsOneAlarm() async {
        system.duringSchedule = { [system, store, id] in
            system.duringSchedule = nil
            await store.start(id: id, recipeTitle: "Suppe", stepNumber: 1, seconds: 60)
        }
        await start()
        #expect(store.timers.count == 1)
        #expect(system.alarms.count == 1)
    }

    @Test func syncDuringPlanningKeepsTheTimer() async {
        system.duringSchedule = { [store] in await store.refresh() }
        await start()
        #expect(timer?.delivery == .alarm)
        #expect(system.alarms.count == 1)
    }

    @Test func alarmMayAppearLateButNotForever() async {
        system.hidesNewAlarms = true
        await start()
        await store.refresh()
        #expect(timer != nil)
        clock.advance(3)
        await store.refresh()
        #expect(timer == nil)
    }

    @Test func pausingWhileNotificationIsAddedLeavesNone() async {
        system.authorization = .denied
        notifier.duringSchedule = { [store, id] in store.pause(id: id) }
        await start()
        #expect(notifier.scheduled.isEmpty)
        #expect(timer?.state == .paused(remaining: 60))
    }
}
