import ActivityKit
import AlarmKit
import AppIntents
import Core
import DesignSystem
import SwiftUI
import WidgetKit

@main
struct CookTimerWidgets: WidgetBundle {
    var body: some Widget {
        CookTimerLiveActivity()
    }
}

/// Entwurf: `docs/motion.md`, Abschnitt 1.
struct CookTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<CookTimerMetadata>.self) { context in
            LockScreenTimer(timer: LiveTimer(attributes: context.attributes, state: context.state))
        } dynamicIsland: { context in
            let timer = LiveTimer(attributes: context.attributes, state: context.state)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: Spacing.small) {
                        TimerSymbol(timer: timer)
                        Text(timer.stepText)
                    }
                    .font(.headline)
                    .environment(\.colorScheme, .dark)
                    .accessibilityHidden(true)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RemainingTime(timer: timer, isDescribed: true)
                        .font(.title2.weight(.semibold))
                        .frame(maxWidth: 110, alignment: .trailing)
                        .environment(\.colorScheme, .dark)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        Text(timer.recipeTitle)
                            .font(.subheadline)
                            .lineLimit(1)
                            .accessibilityHidden(true)
                        TimerProgress(timer: timer)
                        TimerButtons(timer: timer)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .environment(\.colorScheme, .dark)
                }
            } compactLeading: {
                TimerSymbol(timer: timer)
                    .environment(\.colorScheme, .dark)
                    .accessibilityLabel("Küchentimer")
            } compactTrailing: {
                RemainingTime(timer: timer)
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: timer.showsHours ? 60 : 52, alignment: .trailing)
                    .environment(\.colorScheme, .dark)
            } minimal: {
                MinimalTimer(timer: timer)
                    .environment(\.colorScheme, .dark)
                    .accessibilityLabel("Küchentimer")
            }
            .keylineTint(timer.color)
        }
    }
}

/// Anzeigewerte aus Attributen und Zustand des Systems.
struct LiveTimer {
    enum Phase {
        case running(ClosedRange<Date>)
        case paused(remaining: TimeInterval, total: TimeInterval)
        case finished
    }

    let alarmID: UUID
    let recipeTitle: String
    let stepText: String
    let phase: Phase

    init(attributes: AlarmAttributes<CookTimerMetadata>, state: AlarmPresentationState) {
        alarmID = state.alarmID
        recipeTitle = attributes.metadata?.recipeTitle ?? "Küchentimer"
        stepText = attributes.metadata.map { "Schritt \($0.stepNumber)" } ?? "Timer"
        switch state.mode {
        case .countdown(let countdown):
            // Vom Ende her gerechnet, sonst spränge der Balken nach einer Pause auf voll.
            phase = .running(countdown.fireDate.addingTimeInterval(-max(1, countdown.totalCountdownDuration))...countdown.fireDate)
        case .paused(let paused):
            phase = .paused(
                remaining: max(0, paused.totalCountdownDuration - paused.previouslyElapsedDuration),
                total: max(1, paused.totalCountdownDuration)
            )
        case .alert:
            phase = .finished
        @unknown default:
            phase = .finished
        }
    }

    var symbol: String {
        switch phase {
        case .running: "timer"
        case .paused: "pause.fill"
        case .finished: "bell.fill"
        }
    }

    var color: Color {
        switch phase {
        case .running: AppColor.accent
        case .paused: AppColor.warning
        case .finished: AppColor.success
        }
    }

    var isPaused: Bool {
        if case .paused = phase { true } else { false }
    }

    var showsHours: Bool {
        switch phase {
        case .running(let range): range.upperBound.timeIntervalSince(range.lowerBound) >= 3600
        case .paused(let remaining, _): remaining >= 3600
        case .finished: false
        }
    }

    var spokenDescription: String {
        let status = switch phase {
        case .running: "Timer läuft"
        case .paused: "Timer pausiert"
        case .finished: "Timer abgelaufen"
        }
        return "\(recipeTitle), \(stepText), \(status)"
    }
}

private struct LockScreenTimer: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let timer: LiveTimer

    var body: some View {
        VStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.medium) {
                TimerSymbol(timer: timer)
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(timer.recipeTitle)
                        .font(.headline)
                    Text(timer.isPaused ? "\(timer.stepText) · Pausiert" : timer.stepText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .accessibilityHidden(true)
                Spacer(minLength: Spacing.small)
                RemainingTime(timer: timer, isDescribed: true)
                    .font(AppFont.timer)
                    .frame(maxWidth: 150, alignment: .trailing)
            }
            // Die Höhe ist auf 160 pt begrenzt. Bei großer Schrift geht der Platz an Text und Buttons.
            if !dynamicTypeSize.isAccessibilitySize {
                TimerProgress(timer: timer)
            }
            TimerButtons(timer: timer)
        }
        .padding(14)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct TimerSymbol: View {
    let timer: LiveTimer

    var body: some View {
        Image(systemName: timer.symbol)
            .foregroundStyle(timer.color)
            .contentTransition(.symbolEffect(.replace))
    }
}

private struct RemainingTime: View {
    let timer: LiveTimer
    /// VoiceOver nennt zur Zeit auch Rezept, Schritt und Zustand.
    var isDescribed = false

    var body: some View {
        if isDescribed {
            styledText
                .accessibilityLabel(timer.spokenDescription)
                .accessibilityValue(text)
        } else {
            styledText
        }
    }

    private var styledText: some View {
        text
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText(countsDown: true))
    }

    private var text: Text {
        switch timer.phase {
        case .running(let range): Text(timerInterval: range, countsDown: true)
        // Aufgerundet wie in der App.
        case .paused(let remaining, _): Text(DurationText.clock(seconds: Int(remaining.rounded(.up))))
        case .finished: Text("Fertig")
        }
    }
}

private struct TimerProgress: View {
    let timer: LiveTimer

    var body: some View {
        switch timer.phase {
        case .running(let range):
            ProgressView(timerInterval: range, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(timer.color)
                .accessibilityHidden(true)
        case .paused(let remaining, let total):
            ProgressView(value: min(1, remaining / total))
                .tint(timer.color)
                .accessibilityHidden(true)
        case .finished:
            EmptyView()
        }
    }
}

private struct MinimalTimer: View {
    let timer: LiveTimer

    var body: some View {
        switch timer.phase {
        case .running(let range):
            ProgressView(timerInterval: range, countsDown: true) { EmptyView() } currentValueLabel: { icon }
                .progressViewStyle(.circular)
                .tint(timer.color)
        case .paused(let remaining, let total):
            ProgressView(value: min(1, remaining / total)) { EmptyView() } currentValueLabel: { icon }
                .progressViewStyle(.circular)
                .tint(timer.color)
        case .finished:
            TimerSymbol(timer: timer)
        }
    }

    private var icon: some View {
        TimerSymbol(timer: timer)
            .font(.caption2)
    }
}

/// Bei Ablauf leer, „Stopp“ liefert das System.
private struct TimerButtons: View {
    let timer: LiveTimer

    var body: some View {
        switch timer.phase {
        case .running:
            HStack(spacing: Spacing.small) {
                Button(intent: PauseCookTimerIntent(alarmID: timer.alarmID)) { label("Pause", "pause.fill") }
                    .tint(timer.color)
                cancelButton
            }
            .buttonStyle(.bordered)
        case .paused:
            HStack(spacing: Spacing.small) {
                Button(intent: ResumeCookTimerIntent(alarmID: timer.alarmID)) { label("Fortsetzen", "play.fill") }
                    .tint(timer.color)
                cancelButton
            }
            .buttonStyle(.bordered)
        case .finished:
            EmptyView()
        }
    }

    private var cancelButton: some View {
        Button(intent: CancelCookTimerIntent(alarmID: timer.alarmID)) { label("Abbrechen", "xmark") }
            .tint(.gray)
            .foregroundStyle(.primary)
    }

    private func label(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // Der Rahmen des Buttons kommt dazu, zusammen mindestens 44 pt.
            .frame(maxWidth: .infinity, minHeight: 32)
    }
}
