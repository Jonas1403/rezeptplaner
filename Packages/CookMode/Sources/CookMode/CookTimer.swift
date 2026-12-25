import Foundation

/// Ein Küchentimer. Ein laufender Timer kennt nur sein Enddatum und stimmt deshalb auch nach dem Hintergrund.
struct CookTimer: Identifiable, Sendable, Equatable, Codable {
    enum State: Sendable, Equatable, Codable {
        case running(end: Date)
        case paused(remaining: TimeInterval)
    }

    /// Wer den Nutzer am Ende erinnert. Immer höchstens einer.
    enum Delivery: Sendable, Equatable, Codable {
        /// Wird gerade geplant.
        case pending
        case alarm
        case notification
        case none
    }

    /// ID des Rezeptschritts.
    let id: UUID
    /// ID des Alarms oder der Mitteilung. Wechselt, sobald eine laufende Planung nicht mehr gelten soll.
    var runID = UUID()
    let recipeTitle: String
    /// 1-basiert, für die Anzeige.
    let stepNumber: Int
    let totalSeconds: Int
    var state: State
    var delivery = Delivery.none
    /// Erlaubt, aber der Alarm dieses Laufs ließ sich nicht planen.
    var alarmFailed = false
    /// Seit wann der Timer pausiert.
    var pausedAt: Date?
    /// Zuletzt in der App fortgesetzt. Ältere Zeiten der Live-Aktivität sind überholt.
    var resumedAt: Date?
    /// Das System hat einen Wechsel, aber noch keine Zeit gemeldet. Die Restzeit ist nur geschätzt.
    var isEstimated = false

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
        // Ob ein geschätzter Timer abgelaufen ist, weiß nur das System.
        !isEstimated && end.map { $0 <= now } ?? false
    }

    func isRunning(at now: Date) -> Bool {
        end != nil && !isFinished(at: now)
    }
}
