import SwiftUI

public enum TimerDisplayState: Sendable {
    case ready, running, paused, finished
}

/// Große Restzeit mit Fortschritt und Status. Reine Anzeige: Zeitmessung und Buttons liefert der Aufrufer.
public struct TimerDisplay: View {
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
            Text(DurationText.clock(seconds: remainingSeconds))
                .font(AppFont.timer)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                // Aus Entfernung lesbar: Ziffern mindestens in Accessibility-Größe.
                .dynamicTypeSize(DynamicTypeSize.accessibility3...DynamicTypeSize.accessibility5)
            ProgressView(value: progress)
                .tint(statusColor)
            Label(statusText, systemImage: statusSymbol)
                .font(.headline)
                .foregroundStyle(statusColor)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(statusText), noch \(DurationText.spoken(seconds: remainingSeconds))")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var progress: Double {
        1 - min(1, Double(remainingSeconds) / Double(totalSeconds))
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
