import DesignSystem
import SwiftUI

/// Listenzeile zum Blättern zwischen Wochen.
struct WeekSwitcher: View {
    @Binding var week: PlanWeek
    @State private var direction = MotionDirection.forward

    var body: some View {
        VStack(spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.small) {
                arrow("Vorherige Woche", systemImage: "chevron.left") { show(week.previous) }
                ZStack {
                    VStack(spacing: Spacing.xSmall) {
                        Text(week.title())
                            .font(AppFont.cardTitle)
                        Text(week.rangeText)
                            .font(AppFont.metadata)
                            .foregroundStyle(AppColor.secondaryText)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .id(week.start)
                    .directionalTransition(direction)
                }
                .clipped()
                // Nur hier: Die Liste darunter wechselt sofort.
                .animation(Motion.quick, value: week.start)
                .accessibilityElement(children: .combine)
                arrow("Nächste Woche", systemImage: "chevron.right") { show(week.next) }
            }
            if !week.contains(.now) {
                Button {
                    show(PlanWeek(containing: .now))
                } label: {
                    Text("Zur aktuellen Woche")
                        .frame(maxWidth: .infinity, minHeight: TapTarget.minimum)
                        .contentShape(Rectangle())
                }
            }
        }
        // Ohne eigenen Stil würde ein Tipp auf die Listenzeile alle Buttons auslösen.
        .buttonStyle(.borderless)
    }

    private func show(_ target: PlanWeek) {
        direction = week.direction(to: target)
        week = target
    }

    private func arrow(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .frame(minWidth: TapTarget.minimum, minHeight: TapTarget.minimum)
                .contentShape(Rectangle())
        }
        // VoiceOver liest den geänderten Wert nach dem Tippen vor.
        .accessibilityValue(week.title())
    }
}

extension PlanWeek {
    /// Blätterrichtung beim Wechsel zu einer anderen Woche.
    func direction(to other: PlanWeek) -> MotionDirection {
        other.start < start ? .backward : .forward
    }
}
