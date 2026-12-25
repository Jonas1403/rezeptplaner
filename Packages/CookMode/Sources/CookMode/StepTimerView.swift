import DesignSystem
import SwiftUI
import UIKit

/// Timer eines Schritts mit Bedienung.
struct StepTimerView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let id: UUID
    let recipeTitle: String
    let stepNumber: Int
    let seconds: Int
    let store: CookTimerStore

    var body: some View {
        VStack(spacing: Spacing.large) {
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let timer = store.timer(for: id)
                let state = displayState(of: timer, at: context.date)
                VStack(spacing: Spacing.large) {
                    TimerDisplay(
                        remainingSeconds: timer?.remainingSeconds(at: context.date) ?? seconds,
                        totalSeconds: timer?.totalSeconds ?? seconds,
                        state: state
                    )
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Spacing.medium) { buttons(for: state) }
                        VStack(spacing: Spacing.medium) { buttons(for: state) }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .animation(reduceMotion ? nil : Motion.standard, value: state)
                    if timer?.isEstimated == true {
                        Text("Die Restzeit ist geschätzt, bis das System sie meldet.")
                            .font(.footnote)
                            .foregroundStyle(AppColor.secondaryText)
                    } else if state == .running, timer?.delivery == .alarm {
                        Text("Der Timer läuft weiter, auch wenn du die App schließt.")
                            .font(.footnote)
                            .foregroundStyle(AppColor.secondaryText)
                    }
                }
            }
            if let timer = store.timer(for: id), let hint = store.hint(for: timer) {
                hintView(hint)
            }
        }
        .padding(Spacing.large)
        .background(AppColor.surface, in: .rect(cornerRadius: Radius.card))
    }

    @ViewBuilder
    private func buttons(for state: TimerDisplayState) -> some View {
        switch state {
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

    private func hintView(_ hint: CookTimerStore.Hint) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label(hintText(hint), systemImage: "bell.slash")
                .font(.subheadline)
            if let link = settingsLink(for: hint) {
                Button {
                    if let url = URL(string: link.url) { openURL(url) }
                } label: {
                    Text(link.title)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hintText(_ hint: CookTimerStore.Hint) -> String {
        switch hint {
        case .alarmsDenied(notifies: true):
            "Wecker und Timer sind für diese App ausgeschaltet. Du bekommst stattdessen eine Mitteilung. Im Stummmodus oder mit Fokus kannst du sie verpassen."
        case .alarmsDenied(notifies: false):
            "Wecker und Mitteilungen sind für diese App ausgeschaltet. Der Timer meldet sich nur, solange dieser Kochmodus offen ist."
        case .alarmFailed(notifies: true):
            "Der System-Timer ließ sich nicht stellen. Du bekommst stattdessen eine Mitteilung. Im Stummmodus oder mit Fokus kannst du sie verpassen."
        case .alarmFailed(notifies: false):
            "Der System-Timer ließ sich nicht stellen und Mitteilungen sind ausgeschaltet. Der Timer meldet sich nur, solange dieser Kochmodus offen ist."
        }
    }

    private func settingsLink(for hint: CookTimerStore.Hint) -> (title: String, url: String)? {
        switch hint {
        case .alarmsDenied: ("In den Einstellungen erlauben", UIApplication.openSettingsURLString)
        case .alarmFailed(notifies: false): ("Mitteilungen einschalten", UIApplication.openNotificationSettingsURLString)
        case .alarmFailed(notifies: true): nil
        }
    }

    private func start() {
        Task { await store.start(id: id, recipeTitle: recipeTitle, stepNumber: stepNumber, seconds: seconds) }
    }

    private func displayState(of timer: CookTimer?, at date: Date) -> TimerDisplayState {
        guard let timer else { return .ready }
        if timer.isFinished(at: date) { return .finished }
        return timer.end == nil ? .paused : .running
    }
}

/// Aktive Timer anderer Schritte. Antippen führt zum Schritt.
struct OtherTimersView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                            .transition(.timerBar(reduceMotion: reduceMotion))
                    }
                }
                .animation(reduceMotion ? nil : Motion.standard, value: sorted.map(\.id))
            }
            .scrollIndicators(.hidden)
        }
    }

    private func button(for entry: Entry, at date: Date) -> some View {
        let remaining = entry.timer.remainingSeconds(at: date)
        let isFinished = entry.timer.isFinished(at: date)
        let isPaused = entry.timer.end == nil
        let symbol = isFinished ? "bell.fill" : (isPaused ? "pause.fill" : "timer")
        let step = "Schritt \(entry.stepIndex + 1)"
        let estimate = entry.timer.isEstimated ? "ca. " : ""
        let status = isFinished ? "Timer abgelaufen" : (isPaused ? "pausiert, " : "") + "noch " + (entry.timer.isEstimated ? "etwa " : "") + DurationText.spoken(seconds: remaining)
        return Button {
            onSelect(entry.stepIndex)
        } label: {
            Label {
                Text(isFinished ? "\(step): Timer abgelaufen" : "\(step): \(estimate)\(DurationText.clock(seconds: remaining))")
                    .rollingNumber(trigger: remaining, countsDown: true)
            } icon: {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
                    .animation(reduceMotion ? nil : Motion.standard, value: symbol)
            }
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

extension AnyTransition {
    /// Timerleiste und ihre Einträge schieben sich von unten herein.
    static func timerBar(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }
}
