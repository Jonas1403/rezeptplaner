import Foundation
import Observation

/// Mehrere parallele Timer. Das System führt sie als Alarm, ersatzweise erinnert eine lokale Mitteilung.
/// Die Anzeige aktualisiert sich über `TimelineView`.
@MainActor
@Observable
final class CookTimerStore {
    /// Gemeinsam für die ganze App, damit Timer beim Verlassen des Kochmodus weiterlaufen.
    static let shared: CookTimerStore = {
        let arguments = ProcessInfo.processInfo.arguments
        let isScreenshot = arguments.contains("-screenshotTimer")
        let isDemo = isScreenshot || arguments.contains("-demoData")
        var usesSystem = !isDemo
        #if DEBUG
        // UI-Tests prüfen mit Beispielrezepten die echten System-Timer.
        if !isScreenshot, UserDefaults.standard.bool(forKey: "systemTimers") { usesSystem = true }
        #endif
        let store = CookTimerStore(
            system: usesSystem ? AlarmKitTimers() : InertSystemTimers(),
            notifier: usesSystem ? SystemTimerNotifier() : InertNotifier(),
            storage: isDemo ? NoTimerStorage() : DefaultsTimerStorage()
        )
        store.activate()
        return store
    }()

    /// Warum ein Timer nicht als System-Timer läuft.
    enum Hint: Equatable {
        /// Der Nutzer hat Alarme abgelehnt.
        case alarmsDenied(notifies: Bool)
        /// Erlaubt, aber das Planen schlug fehl.
        case alarmFailed(notifies: Bool)
    }

    private(set) var timers: [CookTimer] = []
    /// `nil`, solange noch nicht gefragt wurde.
    private(set) var notificationsAllowed: Bool?
    private(set) var alarmsDenied = false
    private(set) var alarmFailed = false

    @ObservationIgnored private let system: any SystemTimerServing
    @ObservationIgnored private let notifier: any TimerNotifying
    @ObservationIgnored private let storage: any TimerStoring
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var observation: Task<Void, Never>?
    /// Gerade geplante Alarme, die das System noch nicht aufgeführt hat. Ihr Fehlen heißt kurz nach dem Planen noch nichts.
    @ObservationIgnored private var unconfirmedRuns: [UUID: Date] = [:]

    private static let confirmationTime: TimeInterval = 2
    /// So lange bleibt ein ohne Alarm abgelaufener Timer nach einem Neustart der App sichtbar.
    private static let finishedLifetime: TimeInterval = 60 * 60

    init(
        system: any SystemTimerServing,
        notifier: any TimerNotifying,
        storage: any TimerStoring,
        now: @escaping () -> Date = { Date() }
    ) {
        self.system = system
        self.notifier = notifier
        self.storage = storage
        self.now = now
    }

    // MARK: Start der App

    /// Lädt die gespeicherten Timer, gleicht sie mit dem System ab und verfolgt dann dessen Änderungen.
    func activate() {
        guard observation == nil else { return }
        restore()
        redeliver(sync())
        let changes = system.changes()
        observation = Task { [weak self] in
            for await _ in changes {
                guard let self else { return }
                redeliver(sync())
            }
        }
    }

    private func restore() {
        let date = now()
        let alarmIDs = Set((system.currentAlarms() ?? []).map(\.id))
        timers = storage.load().filter { timer in
            if timer.delivery == .alarm || alarmIDs.contains(timer.runID) { return true }
            return timer.end.map { date.timeIntervalSince($0) < Self.finishedLifetime } ?? true
        }
        // Die App endete mitten im Planen. Der Alarm kann trotzdem schon stehen.
        for index in timers.indices where timers[index].delivery == .pending {
            if alarmIDs.contains(timers[index].runID) {
                timers[index].delivery = .alarm
            } else {
                release(timers[index])
                timers[index].runID = UUID()
                timers[index].delivery = .none
            }
        }
        save()
        let undelivered = timers.filter { $0.delivery == .none && $0.isRunning(at: date) }.map(\.id)
        redeliver(undelivered.compactMap(beginRun))
    }

    // MARK: Bedienung

    func timer(for id: UUID) -> CookTimer? {
        timers.first { $0.id == id }
    }

    /// Startet einen Timer. Ein noch laufender oder pausierter Timer bleibt unverändert, ein abgelaufener beginnt neu.
    /// Fragt beim ersten Start nach der Erlaubnis. Der Timer läuft auch ohne.
    func start(id: UUID, recipeTitle: String, stepNumber: Int, seconds: Int) async {
        guard seconds > 0 else { return }
        if let existing = timer(for: id) {
            guard existing.isFinished(at: now()) else { return }
            release(existing)
        }
        let new = CookTimer(
            id: id,
            recipeTitle: recipeTitle,
            stepNumber: stepNumber,
            totalSeconds: seconds,
            state: .running(end: now().addingTimeInterval(TimeInterval(seconds))),
            delivery: .pending
        )
        if let index = index(of: id) {
            timers[index] = new
        } else {
            timers.append(new)
        }
        save()
        await deliver(new.runID)
    }

    func pause(id: UUID) {
        guard let index = index(of: id), case .running(let end) = timers[index].state else { return }
        let remaining = end.timeIntervalSince(now())
        guard remaining > 0 else { return }
        if timers[index].delivery == .alarm {
            guard (try? system.pause(id: timers[index].runID)) != nil else {
                // Das System sieht den Timer anders, etwa weil er gerade abgelaufen ist.
                redeliver(sync())
                return
            }
        } else {
            release(timers[index])
            timers[index].runID = UUID()
            timers[index].delivery = .none
        }
        timers[index].state = .paused(remaining: remaining)
        save()
    }

    func resume(id: UUID) async {
        guard let index = index(of: id), case .paused(let remaining) = timers[index].state else { return }
        let running = CookTimer.State.running(end: now().addingTimeInterval(remaining))
        if timers[index].delivery == .alarm {
            guard (try? system.resume(id: timers[index].runID)) != nil else {
                redeliver(sync())
                return
            }
            timers[index].state = running
            save()
        } else {
            timers[index].state = running
            if let run = beginRun(id) { await deliver(run) }
        }
    }

    /// Bricht ab oder räumt einen abgelaufenen Timer weg.
    func cancel(id: UUID) {
        guard let index = index(of: id) else { return }
        let removed = timers.remove(at: index)
        // Erst speichern: Endet die App dazwischen, räumt der Abgleich beim nächsten Start den Alarm weg.
        save()
        release(removed)
    }

    /// Räumt abgelaufene, bereits gesehene Timer weg. Einen Alarm beendet nur der Nutzer selbst, sonst verstummt er beim Verlassen.
    func removeFinished(among ids: Set<UUID>) {
        for timer in timers where ids.contains(timer.id) && timer.delivery != .alarm && timer.isFinished(at: now()) {
            cancel(id: timer.id)
        }
    }

    /// Zurück in der App: Stand übernehmen und inzwischen erteilte Erlaubnisse nutzen.
    func refresh() async {
        var runs = sync()
        let date = now()
        let wasRefused = alarmsDenied || alarmFailed || notificationsAllowed == false
        for timer in timers where timer.isRunning(at: date) {
            let canUpgrade = timer.delivery == .notification && system.isAuthorized && !alarmFailed
            if canUpgrade || (timer.delivery == .none && wasRefused), let run = beginRun(timer.id) {
                runs.append(run)
            }
        }
        for run in runs { await deliver(run) }
    }

    func hint(for timer: CookTimer) -> Hint? {
        guard !timer.isFinished(at: now()) else { return nil }
        let notifies: Bool
        switch timer.delivery {
        case .alarm, .pending:
            return nil
        case .notification:
            notifies = true
        case .none:
            guard let notificationsAllowed, alarmsDenied || alarmFailed else { return nil }
            notifies = notificationsAllowed
        }
        return alarmsDenied ? .alarmsDenied(notifies: notifies) : .alarmFailed(notifies: notifies)
    }

    #if DEBUG
    enum ScreenshotState: String {
        case running, paused, finished
    }

    /// Setzt einen Timer für CI-Screenshots, ohne Alarm, Mitteilung, Erlaubnisabfrage und Speichern.
    func placeForScreenshot(id: UUID, title: String, seconds: Int, state: ScreenshotState) {
        let remaining = TimeInterval(seconds) * 0.7
        let timerState: CookTimer.State = switch state {
        case .running: .running(end: now().addingTimeInterval(remaining))
        case .paused: .paused(remaining: remaining)
        case .finished: .running(end: now())
        }
        timers = [CookTimer(id: id, recipeTitle: title, stepNumber: 1, totalSeconds: seconds, state: timerState, delivery: .alarm)]
    }
    #endif

    // MARK: Abgleich mit dem System

    /// Übernimmt den Stand des Systems. Liefert die Läufe, die neu geplant werden müssen.
    private func sync() -> [UUID] {
        alarmsDenied = system.isDenied
        if alarmsDenied { return leaveAlarms() }
        guard let alarms = system.currentAlarms() else { return [] }

        let date = now()
        let phases = Dictionary(alarms.map { ($0.id, $0.phase) }, uniquingKeysWith: { _, latest in latest })
        let updated = timers.compactMap { timer -> CookTimer? in
            guard timer.delivery == .alarm else { return timer }
            guard let phase = phases[timer.runID] else {
                // Abgebrochen oder nach dem Klingeln beendet.
                let planned = unconfirmedRuns[timer.runID]
                return planned.map { date.timeIntervalSince($0) < Self.confirmationTime } == true ? timer : nil
            }
            unconfirmedRuns[timer.runID] = nil
            var timer = timer
            timer.state = state(for: phase, current: timer.state, at: date)
            return timer
        }
        if updated != timers {
            timers = updated
            save()
        }
        unconfirmedRuns = unconfirmedRuns.filter { run, _ in timers.contains { $0.runID == run } }

        let known = Set(timers.filter { $0.delivery == .alarm || $0.delivery == .pending }.map(\.runID))
        for alarm in alarms where !known.contains(alarm.id) {
            try? system.cancel(id: alarm.id)
        }
        return []
    }

    /// Ohne Zeitangabe des Systems gilt die eigene Rechnung, bis die Live-Aktivität die genaue Zeit meldet.
    private func state(for phase: SystemAlarm.Phase, current: CookTimer.State, at date: Date) -> CookTimer.State {
        switch (phase, current) {
        case (.countdown(let end?), _): .running(end: end)
        case (.countdown(nil), .paused(let remaining)): .running(end: date.addingTimeInterval(remaining))
        case (.countdown(nil), .running): current
        case (.paused(let remaining?), _): .paused(remaining: remaining)
        case (.paused(nil), .running(let end)): .paused(remaining: max(0, end.timeIntervalSince(date)))
        case (.paused(nil), .paused): current
        case (.alerting, .running(let end)) where end <= date: current
        case (.alerting, _): .running(end: date)
        }
    }

    /// Die Erlaubnis wurde entzogen: Kein Alarm klingelt mehr, also übernehmen Mitteilungen.
    private func leaveAlarms() -> [UUID] {
        let date = now()
        var runs: [UUID] = []
        for timer in timers where timer.delivery == .alarm {
            guard let run = beginRun(timer.id) else { continue }
            if timer.isRunning(at: date) {
                runs.append(run)
            } else {
                setDelivery(.none, for: run)
            }
        }
        return runs
    }

    // MARK: Planen

    /// Beginnt einen neuen Lauf. Eine ältere, noch laufende Planung erkennt daran, dass sie überholt ist.
    private func beginRun(_ id: UUID) -> UUID? {
        guard let index = index(of: id) else { return nil }
        release(timers[index])
        let run = UUID()
        timers[index].runID = run
        timers[index].delivery = .pending
        save()
        return run
    }

    private func redeliver(_ runs: [UUID]) {
        guard !runs.isEmpty else { return }
        Task {
            for run in runs { await deliver(run) }
        }
    }

    /// Plant den Alarm, sonst eine Mitteilung. Nach jedem `await` kann der Lauf pausiert, abgebrochen oder ersetzt sein.
    private func deliver(_ run: UUID) async {
        let isAuthorized = await system.requestAuthorization()
        alarmsDenied = system.isDenied
        guard let timer = pendingTimer(run) else { return }
        if isAuthorized {
            do {
                try await system.schedule(
                    id: run,
                    recipeTitle: timer.recipeTitle,
                    stepNumber: timer.stepNumber,
                    after: timer.end?.timeIntervalSince(now()) ?? 0
                )
                guard setDelivery(.alarm, for: run) else {
                    try? system.cancel(id: run)
                    return
                }
                alarmFailed = false
                unconfirmedRuns[run] = now()
                redeliver(sync())
                return
            } catch {
                // Falls doch etwas geplant wurde: nie Alarm und Mitteilung zugleich.
                try? system.cancel(id: run)
            }
        }
        alarmFailed = !alarmsDenied
        await deliverNotification(run)
    }

    private func deliverNotification(_ run: UUID) async {
        if notificationsAllowed != true, pendingTimer(run) != nil {
            notificationsAllowed = await notifier.requestAuthorization()
        }
        guard let timer = pendingTimer(run), let end = timer.end else { return }
        guard notificationsAllowed == true else {
            setDelivery(.none, for: run)
            return
        }
        await notifier.schedule(
            id: run,
            title: "\(timer.recipeTitle), Schritt \(timer.stepNumber)",
            after: end.timeIntervalSince(now())
        )
        if !setDelivery(.notification, for: run) { notifier.cancel(id: run) }
    }

    /// Der Timer, solange dieser Lauf noch gilt und Restzeit hat.
    private func pendingTimer(_ run: UUID) -> CookTimer? {
        guard let timer = timers.first(where: { $0.runID == run }) else { return nil }
        guard timer.isRunning(at: now()) else {
            // Während der Abfrage abgelaufen.
            setDelivery(.none, for: run)
            return nil
        }
        return timer
    }

    @discardableResult
    private func setDelivery(_ delivery: CookTimer.Delivery, for run: UUID) -> Bool {
        guard let index = timers.firstIndex(where: { $0.runID == run }) else { return false }
        timers[index].delivery = delivery
        save()
        return true
    }

    private func release(_ timer: CookTimer) {
        switch timer.delivery {
        case .alarm:
            try? system.cancel(id: timer.runID)
        case .notification:
            notifier.cancel(id: timer.runID)
        case .pending:
            try? system.cancel(id: timer.runID)
            notifier.cancel(id: timer.runID)
        case .none:
            break
        }
    }

    private func index(of id: UUID) -> Int? {
        timers.firstIndex { $0.id == id }
    }

    private func save() {
        storage.save(timers)
    }
}
