import DesignSystem
import SwiftUI

/// Listenzeile zum Blättern zwischen Wochen.
struct WeekSwitcher: View {
    @Binding var week: PlanWeek

    var body: some View {
        VStack(spacing: Spacing.xSmall) {
            HStack(spacing: Spacing.small) {
                arrow("Vorherige Woche", systemImage: "chevron.left") { week = week.previous }
                VStack(spacing: Spacing.xSmall) {
                    Text(week.title())
                        .font(AppFont.cardTitle)
                    Text(week.rangeText)
                        .font(AppFont.metadata)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                arrow("Nächste Woche", systemImage: "chevron.right") { week = week.next }
            }
            if !week.contains(.now) {
                Button {
                    week = PlanWeek(containing: .now)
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
