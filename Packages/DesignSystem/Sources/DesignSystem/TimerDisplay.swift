import SwiftUI

public enum TimerDisplayState: Sendable {
    case ready, running, paused, finished
}

/// Große Restzeit in einem Ring, der sich mit der Zeit leert, dazu der Status. Reine Anzeige: Zeitmessung und Buttons
/// liefert der Aufrufer, `remainingSeconds` muss dafür nur im Sekundentakt kommen.
public struct TimerDisplay: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var finishCount = 0
    private let title: String
    private let remainingSeconds: Int
    private let totalSeconds: Int
    private let state: TimerDisplayState

    public init(title: String = "Timer", remainingSeconds: Int, totalSeconds: Int, state: TimerDisplayState) {
        self.title = title
        self.remainingSeconds = max(0, remainingSeconds)
        self.totalSeconds = max(1, totalSeconds)
        self.state = state
    }

    public var body: some View {
        VStack(spacing: Spacing.small) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
            if dynamicTypeSize.isAccessibilitySize {
                // Bei großer Schrift braucht der Text den Platz, den ein Ring einnähme.
                digits
                ProgressView(value: shownFraction)
                    .tint(statusColor)
                    .animation(progressAnimation, value: shownFraction)
            } else {
                ring
            }
            Label {
                Text(statusText)
                    .contentTransition(.opacity)
            } icon: {
                Image(systemName: statusSymbol)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: finishCount)
            }
            .font(.headline)
            .foregroundStyle(statusColor)
            .animation(reduceMotion ? nil : Motion.standard, value: state)
        }
        .onChange(of: state) { _, newState in
            if newState == .finished, !reduceMotion { finishCount += 1 }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(statusText), noch \(DurationText.spoken(seconds: remainingSeconds))")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var digits: some View {
        Text(DurationText.clock(seconds: remainingSeconds))
            .font(AppFont.timer)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // Aus Entfernung lesbar: Ziffern mindestens in Accessibility-Größe.
            .dynamicTypeSize(DynamicTypeSize.accessibility3...DynamicTypeSize.accessibility5)
            .rollingNumber(trigger: remainingSeconds, countsDown: true)
    }

    private var ring: some View {
        digits
            .padding(.horizontal, Spacing.xLarge)
            .frame(width: 220, height: 220)
            .background {
                ZStack {
                    Circle()
                        .stroke(.quaternary, lineWidth: Self.ringWidth)
                    // Leert sich im Uhrzeigersinn ab 12 Uhr.
                    Circle()
                        .trim(from: 1 - shownFraction, to: 1)
                        .stroke(statusColor, style: StrokeStyle(lineWidth: Self.ringWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(progressAnimation, value: shownFraction)
                }
                .padding(Self.ringWidth / 2)
            }
    }

    private static let ringWidth: CGFloat = 10

    /// Anteil der Restzeit. Läuft der Timer, schon der Stand am Ende dieser Sekunde, den die Animation gleichmäßig erreicht.
    /// Abgelaufen schließt sich der Ring wieder.
    private var shownFraction: Double {
        let seconds = switch state {
        case .running where !reduceMotion: max(0, remainingSeconds - 1)
        case .ready, .running, .paused: remainingSeconds
        case .finished: totalSeconds
        }
        return min(1, Double(seconds) / Double(totalSeconds))
    }

    private var progressAnimation: Animation? {
        if reduceMotion { return nil }
        return state == .running ? .linear(duration: 1) : Motion.standard
    }

    private var statusText: String {
        switch state {
        case .ready: "Bereit"
        case .running: "Läuft"
        case .paused: "Pausiert"
        case .finished: "Fertig"
        }
    }

    private var statusSymbol: String {
        switch state {
        case .ready: "timer"
        case .running: "play.fill"
        case .paused: "pause.fill"
        case .finished: "checkmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch state {
        case .ready, .running: .primary
        case .paused: AppColor.warning
        case .finished: AppColor.success
        }
    }
}

#Preview {
    VStack(spacing: Spacing.xxLarge) {
        TimerDisplay(title: "Linsen kochen", remainingSeconds: 754, totalSeconds: 1200, state: .running)
        TimerDisplay(remainingSeconds: 0, totalSeconds: 60, state: .finished)
    }
    .padding(Spacing.large)
}
