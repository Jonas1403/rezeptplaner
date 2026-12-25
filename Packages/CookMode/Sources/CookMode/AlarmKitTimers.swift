import ActivityKit
import AlarmKit
import Core
import DesignSystem
import Foundation
import SwiftUI

/// Küchentimer als System-Timer über AlarmKit.
struct AlarmKitTimers: SystemTimerServing {
    var isDenied: Bool { AlarmManager.shared.authorizationState == .denied }
    var isAuthorized: Bool { AlarmManager.shared.authorizationState == .authorized }

    func requestAuthorization() async -> Bool {
        await AlarmKitCalls.requestAuthorization()
    }

    func schedule(id: UUID, recipeTitle: String, stepNumber: Int, after seconds: TimeInterval) async throws {
        try await AlarmKitCalls.schedule(id: id, recipeTitle: recipeTitle, stepNumber: stepNumber, after: seconds)
    }

    func pause(id: UUID) throws {
        try AlarmManager.shared.pause(id: id)
    }

    func resume(id: UUID) throws {
        try AlarmManager.shared.resume(id: id)
    }

    func cancel(id: UUID) throws {
        let isAlerting = try AlarmManager.shared.alarms.contains { $0.id == id && $0.state == .alerting }
        if isAlerting {
            try AlarmManager.shared.stop(id: id)
        } else {
            try AlarmManager.shared.cancel(id: id)
        }
    }

    func currentAlarms() -> [SystemAlarm]? {
        guard let alarms = try? AlarmManager.shared.alarms else { return nil }
        // `Alarm` kennt keine Restzeit, die steht nur in der Live-Aktivität.
        let modes = Dictionary(
            Activity<AlarmAttributes<CookTimerMetadata>>.activities.map { ($0.content.state.alarmID, $0.content.state.mode) },
            uniquingKeysWith: { _, latest in latest }
        )
        return alarms.map { SystemAlarm(id: $0.id, phase: phase(of: $0.state, mode: modes[$0.id])) }
    }

    func changes() -> AsyncStream<Void> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task.detached {
                await AlarmKitCalls.observe { continuation.yield() }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Die Live-Aktivität kann dem Alarm kurz hinterherhinken. Ihre Zeiten zählen nur, wenn der Modus passt.
    private func phase(of state: Alarm.State, mode: AlarmPresentationState.Mode?) -> SystemAlarm.Phase {
        switch state {
        case .alerting:
            return .alerting
        case .paused:
            guard case .paused(let paused)? = mode else { return .paused(remaining: nil) }
            return .paused(remaining: max(0, paused.totalCountdownDuration - paused.previouslyElapsedDuration))
        case .scheduled, .countdown:
            guard case .countdown(let countdown)? = mode else { return .countdown(end: nil) }
            return .countdown(end: countdown.fireDate, since: countdown.startDate)
        @unknown default:
            return .countdown(end: nil)
        }
    }
}

/// Bewusst nicht an den MainActor gebunden: So verlassen AlarmManager, Konfiguration und Activity nie ihre Isolation.
private enum AlarmKitCalls {
    typealias TimerActivity = Activity<AlarmAttributes<CookTimerMetadata>>

    static func requestAuthorization() async -> Bool {
        switch AlarmManager.shared.authorizationState {
        case .authorized: return true
        case .denied: return false
        default: return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
        }
    }

    static func schedule(id: UUID, recipeTitle: String, stepNumber: Int, after seconds: TimeInterval) async throws {
        let title: LocalizedStringResource = "\(recipeTitle), Schritt \(stepNumber)"
        let presentation = AlarmPresentation(
            alert: alert(title: "\(recipeTitle), Schritt \(stepNumber): Timer abgelaufen"),
            countdown: AlarmPresentation.Countdown(
                title: title,
                pauseButton: AlarmButton(text: "Pause", textColor: .white, systemImageName: "pause.fill")
            ),
            paused: AlarmPresentation.Paused(
                title: title,
                resumeButton: AlarmButton(text: "Fortsetzen", textColor: .white, systemImageName: "play.fill")
            )
        )
        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: CookTimerMetadata(recipeTitle: recipeTitle, stepNumber: stepNumber),
            tintColor: tint
        )
        let configuration = AlarmManager.AlarmConfiguration<CookTimerMetadata>.timer(
            duration: seconds,
            attributes: attributes,
            stopIntent: nil,
            secondaryIntent: nil,
            sound: .default
        )
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
    }

    static func observe(_ report: @escaping @Sendable () -> Void) async {
        await withDiscardingTaskGroup { group in
            group.addTask {
                for await _ in AlarmManager.shared.alarmUpdates { report() }
            }
            group.addTask { await observeActivities(report) }
        }
    }

    private static func observeActivities(_ report: @escaping @Sendable () -> Void) async {
        await withDiscardingTaskGroup { group in
            var observed: Set<String> = []
            for id in TimerActivity.activities.map(\.id) where observed.insert(id).inserted {
                group.addTask { await observeContent(of: id, report) }
            }
            for await activity in TimerActivity.activityUpdates {
                let id = activity.id
                report()
                if observed.insert(id).inserted {
                    group.addTask { await observeContent(of: id, report) }
                }
            }
        }
    }

    private static func observeContent(of id: String, _ report: @Sendable () -> Void) async {
        guard let activity = TimerActivity.activities.first(where: { $0.id == id }) else { return }
        for await _ in activity.contentUpdates { report() }
    }

    private static func alert(title: LocalizedStringResource) -> AlarmPresentation.Alert {
        if #available(iOS 26.1, *) {
            AlarmPresentation.Alert(title: title)
        } else {
            AlarmPresentation.Alert(
                title: title,
                stopButton: AlarmButton(text: "Stopp", textColor: .white, systemImageName: "stop.fill")
            )
        }
    }

    /// Fest aufgelöst, weil das System die Farbe außerhalb der App speichert. Dunkle Variante: Der Alarm liegt auf dunklem Grund.
    private static var tint: Color {
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        return Color(AppColor.accent.resolve(in: environment))
    }
}
