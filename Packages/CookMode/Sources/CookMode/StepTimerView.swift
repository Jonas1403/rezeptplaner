import DesignSystem
import SwiftUI
import UIKit

/// Timer eines Schritts mit Bedienung.
struct StepTimerView: View {
    @Environment(\.openURL) private var openURL
    let id: UUID
    let title: String
    let seconds: Int
    let store: CookTimerStore

    var body: some View {
        VStack(spacing: Spacing.large) {
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let timer = store.timer(for: id)
                VStack(spacing: Spacing.large) {
                    TimerDisplay(
                        remainingSeconds: timer?.remainingSeconds(at: context.date) ?? seconds,
                        totalSeconds: timer?.totalSeconds ?? seconds,
                        state: displayState(of: timer, at: context.date)
                    )
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Spacing.medium) { buttons(for: timer, at: context.date) }
                        VStack(spacing: Spacing.medium) { buttons(for: timer, at: context.date) }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    if displayState(of: timer, at: context.date) == .running, store.notificationsAllowed != false {
                        Text("Der Timer bleibt aktiv, auch wenn du den Kochmodus verlässt.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if store.notificationsAllowed == false {
                notificationHint
            }
        }
        .padding(Spacing.large)
        .background(AppColor.surface, in: .rect(cornerRadius: Radius.card))
    }

    @ViewBuilder
    private func buttons(for timer: CookTimer?, at date: Date) -> some View {
        switch displayState(of: timer, at: date) {
        case .ready:
            Button("Timer starten", systemImage: "play.fill", action: start)
        case .running:
            Button("Pause", systemImage: "pause.fill") { store.pause(id: id) }
            Button("Abbrechen", systemImage: "xmark", role: .destructive) { store.cancel(id: id) }
        case .paused:
            Button("Fortsetzen", systemImage: "play.fill") {
                Task { await store.resume(id: id) }
            }
            Button("Abbrechen", systemImage: "xmark", role: .destructive) { store.cancel(id: id) }
        case .finished:
            Button("Erledigt", systemImage: "checkmark") { store.cancel(id: id) }
            Button("Neu starten", systemImage: "arrow.counterclockwise", action: start)
        }
    }

    private var notificationHint: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label("Mitteilungen sind ausgeschaltet. Der Timer meldet sich nur, solange dieser Kochmodus offen ist.", systemImage: "bell.slash")
                .font(.subheadline)
            Button {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            } label: {
                Text("Mitteilungen einschalten")
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func start() {
        Task { await store.start(id: id, title: title, seconds: seconds) }
    }

    private func displayState(of timer: CookTimer?, at date: Date) -> TimerDisplayState {
        guard let timer else { return .ready }
        if timer.isFinished(at: date) { return .finished }
        return timer.end == nil ? .paused : .running
    }
}

/// Aktive Timer anderer Schritte. Antippen führt zum Schritt.
struct OtherTimersView: View {
    struct Entry: Identifiable {
        let timer: CookTimer
        let stepIndex: Int
        var id: UUID { timer.id }
    }

    let entries: [Entry]
    let onSelect: (Int) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            // Abgelaufene zuerst, sonst nach Schritt.
            let sorted = entries.sorted {
                let first = $0.timer.isFinished(at: context.date)
                let second = $1.timer.isFinished(at: context.date)
                return first == second ? $0.stepIndex < $1.stepIndex : first
            }
            ScrollView(.horizontal) {
                HStack(spacing: Spacing.small) {
                    ForEach(sorted) { entry in
                        button(for: entry, at: context.date)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func button(for entry: Entry, at date: Date) -> some View {
        let remaining = entry.timer.remainingSeconds(at: date)
        let isFinished = entry.timer.isFinished(at: date)
        let isPaused = entry.timer.end == nil
        let step = "Schritt \(entry.stepIndex + 1)"
        let status = isFinished ? "Timer abgelaufen" : (isPaused ? "pausiert, " : "") + "noch " + DurationText.spoken(seconds: remaining)
        return Button {
            onSelect(entry.stepIndex)
        } label: {
            Label(
                isFinished ? "\(step): Timer abgelaufen" : "\(step): \(DurationText.clock(seconds: remaining))",
                systemImage: isFinished ? "bell.fill" : (isPaused ? "pause.fill" : "timer")
            )
            .monospacedDigit()
            .fontWeight(isFinished ? .bold : .regular)
            .frame(minHeight: TapTarget.minimum)
        }
        .buttonStyle(.bordered)
        .tint(isFinished ? AppColor.success : AppColor.accent)
        .accessibilityLabel("\(step), \(status)")
        .accessibilityHint("Zeigt den Schritt.")
    }
}
