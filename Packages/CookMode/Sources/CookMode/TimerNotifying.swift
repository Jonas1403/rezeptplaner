import Foundation
import UserNotifications

/// Lokale Mitteilungen für abgelaufene Timer, falls kein System-Timer möglich ist. Die ID gehört zu genau einem Lauf.
@MainActor
protocol TimerNotifying {
    /// Aktueller Stand ohne Nachfrage, `nil`, solange der Nutzer nicht entschieden hat.
    func authorization() async -> Bool?
    func requestAuthorization() async -> Bool
    func schedule(id: UUID, title: String, after seconds: TimeInterval) async
    func cancel(id: UUID)
}

struct SystemTimerNotifier: TimerNotifying {
    func authorization() async -> Bool? {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { @Sendable settings in
                switch settings.authorizationStatus {
                case .notDetermined: continuation.resume(returning: nil)
                case .denied: continuation.resume(returning: false)
                default: continuation.resume(returning: true)
                }
            }
        }
    }

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            // Der Rückruf kommt auf einem Hintergrund-Thread, deshalb ausdrücklich @Sendable statt MainActor.
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { @Sendable granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }

    func schedule(id: UUID, title: String, after seconds: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = "Timer abgelaufen"
        content.body = title
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: identifier(id), content: content, trigger: trigger)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            UNUserNotificationCenter.current().add(request) { @Sendable _ in
                continuation.resume()
            }
        }
    }

    func cancel(id: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier(id)])
        center.removeDeliveredNotifications(withIdentifiers: [identifier(id)])
    }

    private func identifier(_ id: UUID) -> String {
        "cook-timer-\(id.uuidString)"
    }
}

/// Für Demo- und Screenshot-Betrieb: fragt nichts und plant nichts.
struct InertNotifier: TimerNotifying {
    func authorization() async -> Bool? { true }
    func requestAuthorization() async -> Bool { true }
    func schedule(id: UUID, title: String, after seconds: TimeInterval) async {}
    func cancel(id: UUID) {}
}
