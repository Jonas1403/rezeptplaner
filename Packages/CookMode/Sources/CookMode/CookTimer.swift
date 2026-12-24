import Foundation
import Observation

/// Ein Küchentimer. Ein laufender Timer kennt nur sein Enddatum und stimmt deshalb auch nach dem Hintergrund.
struct CookTimer: Identifiable, Sendable, Equatable {
    enum State: Sendable, Equatable {
        case running(end: Date)
        case paused(remaining: TimeInterval)
    }

    /// ID des Rezeptschritts.
    let id: UUID
    let title: String
    let totalSeconds: Int
    var state: State

    /// Restzeit in Sekunden, aufgerundet: 0 erst, wenn der Timer wirklich abgelaufen ist.
    func remainingSeconds(at now: Date) -> Int {
        switch state {
        case .running(let end): max(0, Int(end.timeIntervalSince(now).rounded(.up)))
        case .paused(let remaining): Int(remaining.rounded(.up))
        }
    }

    /// Enddatum, solange der Timer nicht pausiert ist.
    var end: Date? {
        if case .running(let end) = state { end } else { nil }
    }

    func isFinished(at now: Date) -> Bool {
        end.map { $0 <= now } ?? false
    }
}

/// Mehrere parallele Timer eines Kochvorgangs. Die Anzeige aktualisiert sich über `TimelineView`.
@MainActor
@Observable
final class CookTimerStore {
    /// Gemeinsam für die ganze App, damit Timer beim Verlassen des Kochmodus weiterlaufen.
    static let shared = CookTimerStore(notifier: SystemTimerNotifier())

    private(set) var timers: [CookTimer] = []
    /// `nil`, solange noch nicht gefragt wurde.
    private(set) var notificationsAllowed: Bool?

    @ObservationIgnored private let notifier: any TimerNotifying
    @ObservationIgnored private let now: () -> Date

    init(notifier: any TimerNotifying, now: @escaping () -> Date = { Date() }) {
        self.notifier = notifier
        self.now = now
    }

    func timer(for id: UUID) -> CookTimer? {
        timers.first { $0.id == id }
    }

    /// Startet einen Timer. Ein noch laufender oder pausierter Timer bleibt unverändert, ein abgelaufener beginnt neu.
    /// Fragt beim ersten Start nach der Erlaubnis für Mitteilungen. Der Timer läuft auch ohne.
    func start(id: UUID, title: String, seconds: Int) async {
        guard seconds > 0 else { return }
        if let existing = timer(for: id), !existing.isFinished(at: now()) { return }
        let end = now().addingTimeInterval(TimeInterval(seconds))
        let new = CookTimer(id: id, title: title, totalSeconds: seconds, state: .running(end: end))
        if let index = timers.firstIndex(where: { $0.id == id }) {
            timers[index] = new
        } else {
            timers.append(new)
        }
        await scheduleNotification(for: id)
    }

    func pause(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }),
              case .running(let end) = timers[index].state else { return }
        let remaining = end.timeIntervalSince(now())
        guard remaining > 0 else { return }
        timers[index].state = .paused(remaining: remaining)
        notifier.cancel(id: id)
    }

    func resume(id: UUID) async {
        guard let index = timers.firstIndex(where: { $0.id == id }),
              case .paused(let remaining) = timers[index].state else { return }
        timers[index].state = .running(end: now().addingTimeInterval(remaining))
        await scheduleNotification(for: id)
    }

    /// Bricht ab oder räumt einen abgelaufenen Timer weg.
    func cancel(id: UUID) {
        timers.removeAll { $0.id == id }
        notifier.cancel(id: id)
    }

    /// Räumt abgelaufene, bereits gesehene Timer weg.
    func removeFinished(among ids: Set<UUID>) {
        for timer in timers where ids.contains(timer.id) && timer.isFinished(at: now()) {
            cancel(id: timer.id)
        }
    }

    /// Nach einer Ablehnung: Hat der Nutzer Mitteilungen inzwischen erlaubt, bekommen laufende Timer noch eine.
    func retryNotifications() async {
        guard notificationsAllowed == false else { return }
        for timer in timers {
            await scheduleNotification(for: timer.id)
        }
    }

    #if DEBUG
    enum ScreenshotState: String {
        case running, paused, finished
    }

    /// Setzt einen Timer für CI-Screenshots, ohne Mitteilung und ohne Erlaubnisabfrage.
    func placeForScreenshot(id: UUID, title: String, seconds: Int, state: ScreenshotState) {
        let remaining = TimeInterval(seconds) * 0.7
        let timerState: CookTimer.State = switch state {
        case .running: .running(end: now().addingTimeInterval(remaining))
        case .paused: .paused(remaining: remaining)
        case .finished: .running(end: now())
        }
        timers = [CookTimer(id: id, title: title, totalSeconds: seconds, state: timerState)]
    }
    #endif

    private func scheduleNotification(for id: UUID) async {
        guard let scheduled = timer(for: id), case .running(let end) = scheduled.state else { return }
        if notificationsAllowed != true {
            notificationsAllowed = await notifier.requestAuthorization()
        }
        // Während der Abfrage kann der Timer pausiert, abgebrochen oder abgelaufen sein.
        let interval = end.timeIntervalSince(now())
        guard notificationsAllowed == true, timer(for: id) == scheduled, interval > 0 else { return }
        await notifier.schedule(id: id, title: scheduled.title, after: interval)
        // Wurde er währenddessen neu gestartet, hat der neue Lauf die Mitteilung mit derselben ID selbst ersetzt.
        guard let current = timer(for: id), case .running = current.state else {
            notifier.cancel(id: id)
            return
        }
    }
}
