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

    @ObservationIgnored private let system: any SystemTimerServing
    @ObservationIgnored private let notifier: any TimerNotifying
    @ObservationIgnored private let storage: any TimerStoring
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var observation: Task<Void, Never>?
    /// Gerade geplante Alarme, die das System noch nicht aufgeführt hat. Ihr Fehlen heißt kurz nach dem Planen noch nichts.
    @ObservationIgnored private var unconfirmedRuns: [UUID: Date] = [:]

    private static let confirmationTime: TimeInterval = 2
    /// So lange bleibt ein ohne Alarm abgelaufener Timer sichtbar.
    private static let finishedLifetime: TimeInterval = 60 * 60
    /// Danach kocht niemand mehr weiter. Betrifft auch Timer gelöschter Rezepte, die sonst niemand mehr abbrechen könnte.
    private static let pausedLifetime: TimeInterval = 24 * 60 * 60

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
        timers = storage.load()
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
        // Während die App beendet war, kann der Timer unbemerkt pausiert worden sein.
        for index in timers.indices where timers[index].delivery == .alarm { timers[index].isEstimated = true }
        save()
        removeExpired()
        let undelivered = timers.filter { $0.delivery == .none && $0.isRunning(at: date) }.map(\.id)
        redeliver(undelivered.compactMap(beginRun))
    }

    /// Räumt Timer weg, die niemand mehr braucht.
    private func removeExpired() {
        let date = now()
        for timer in timers {
            let isExpired = switch timer.state {
            case .running(let end):
                timer.delivery != .alarm && date.timeIntervalSince(end) >= Self.finishedLifetime
            case .paused:
                timer.pausedAt.map { date.timeIntervalSince($0) >= Self.pausedLifetime } ?? false
            }
            if isExpired { cancel(id: timer.id) }
        }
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
        await deliver(new.runID, mayAsk: true)
    }

    func pause(id: UUID) {
        guard let index = index(of: id), case .running(let end) = timers[index].state else { return }
        let date = now()
        guard timers[index].isRunning(at: date) else { return }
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
        timers[index].state = .paused(remaining: max(0, end.timeIntervalSince(date)))
        timers[index].pausedAt = date
        save()
    }

    func resume(id: UUID) async {
        guard let index = index(of: id), case .paused(let remaining) = timers[index].state else { return }
        let date = now()
        let running = CookTimer.State.running(end: date.addingTimeInterval(remaining))
        if timers[index].delivery == .alarm {
            guard (try? system.resume(id: timers[index].runID)) != nil else {
                redeliver(sync())
                return
            }
            timers[index].state = running
            timers[index].pausedAt = nil
            timers[index].resumedAt = date
            save()
        } else {
            timers[index].state = running
            timers[index].pausedAt = nil
            if let run = beginRun(id) { await deliver(run, mayAsk: true) }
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

    /// Zurück in der App: Stand übernehmen und geänderte Erlaubnisse berücksichtigen. Fragt nie nach.
    func refresh() async {
        notificationsAllowed = await notifier.authorization()
        var runs = sync()
        removeExpired()
        let date = now()
        for timer in timers where timer.isRunning(at: date) {
            let isStuck = timer.delivery == .none && (system.isAuthorized || notificationsAllowed == true)
            let canUpgrade = timer.delivery == .notification && system.isAuthorized && !timer.alarmFailed
            let lostNotification = timer.delivery == .notification && notificationsAllowed != true
            if isStuck || canUpgrade || lostNotification, let run = beginRun(timer.id) { runs.append(run) }
        }
        for run in runs { await deliver(run, mayAsk: false) }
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
            guard alarmsDenied || timer.alarmFailed else { return nil }
            // Pausiert und noch nicht gefragt: Das Fortsetzen fragt.
            guard notificationsAllowed != nil || timer.end != nil else { return nil }
            notifies = notificationsAllowed == true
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
            return adopting(phase, in: timer, at: date)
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
    private func adopting(_ phase: SystemAlarm.Phase, in timer: CookTimer, at date: Date) -> CookTimer {
        var timer = timer
        switch (phase, timer.state) {
        case (.countdown(let end?, let since), _) where !isOutdated(since, for: timer):
            timer.state = .running(end: end)
            timer.isEstimated = false
        case (.countdown, .paused(let remaining)):
            timer.state = .running(end: date.addingTimeInterval(remaining))
            timer.isEstimated = true
        case (.paused(let remaining?), _):
            timer.state = .paused(remaining: remaining)
            timer.isEstimated = false
        case (.paused(nil), .running(let end)):
            timer.state = .paused(remaining: max(0, end.timeIntervalSince(date)))
            timer.isEstimated = true
        case (.alerting, _):
            timer.state = .running(end: min(timer.end ?? date, date))
            timer.isEstimated = false
        case (.countdown, .running), (.paused(nil), .paused):
            break
        }
        timer.pausedAt = timer.end == nil ? timer.pausedAt ?? date : nil
        return timer
    }

    /// Kurz nach dem Fortsetzen in der App kann die Live-Aktivität noch den vorigen Lauf zeigen.
    private func isOutdated(_ since: Date?, for timer: CookTimer) -> Bool {
        guard let since, let resumedAt = timer.resumedAt else { return false }
        return since < resumedAt.addingTimeInterval(-1)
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
        timers[index].alarmFailed = false
        timers[index].isEstimated = false
        save()
        return run
    }

    private func redeliver(_ runs: [UUID]) {
        guard !runs.isEmpty else { return }
        Task {
            for run in runs { await deliver(run, mayAsk: false) }
        }
    }

    /// Plant den Alarm, sonst eine Mitteilung. Nach jedem `await` kann der Lauf pausiert, abgebrochen oder ersetzt sein.
    /// - Parameter mayAsk: Nur nach einem Tipp des Nutzers `true`.
    private func deliver(_ run: UUID, mayAsk: Bool) async {
        let isAuthorized = mayAsk ? await system.requestAuthorization() : system.isAuthorized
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
                unconfirmedRuns[run] = now()
                redeliver(sync())
                return
            } catch {
                // Falls doch etwas geplant wurde: nie Alarm und Mitteilung zugleich.
                try? system.cancel(id: run)
            }
        }
        guard let index = timers.firstIndex(where: { $0.runID == run }) else { return }
        timers[index].alarmFailed = !alarmsDenied
        await deliverNotification(run, mayAsk: mayAsk)
    }

    private func deliverNotification(_ run: UUID, mayAsk: Bool) async {
        // Immer frisch: Der Nutzer kann Mitteilungen inzwischen ausgeschaltet haben.
        notificationsAllowed = await notifier.authorization()
        if notificationsAllowed == nil, mayAsk, pendingTimer(run) != nil {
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
