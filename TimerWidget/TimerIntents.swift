import AlarmKit
import AppIntents
import Foundation

// Gehört zu App UND TimerWidget: Das Widget braucht die Typen für die Buttons, ausgeführt werden sie im Prozess
// der App. Nur dort kennt der AlarmManager die Alarme. Die App erfährt die Änderung über `alarmUpdates`.

struct PauseCookTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Küchentimer pausieren"
    static let isDiscoverable = false

    @Parameter(title: "Timer")
    var alarmID: String

    init() {}

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.pause(id: id) }
        return .result()
    }
}

struct ResumeCookTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Küchentimer fortsetzen"
    static let isDiscoverable = false

    @Parameter(title: "Timer")
    var alarmID: String

    init() {}

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.resume(id: id) }
        return .result()
    }
}

struct CancelCookTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Küchentimer abbrechen"
    static let isDiscoverable = false

    @Parameter(title: "Timer")
    var alarmID: String

    init() {}

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.cancel(id: id) }
        return .result()
    }
}
