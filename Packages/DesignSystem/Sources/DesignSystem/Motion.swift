import SwiftUI

/// Kurven für Bewegungen. Regeln und Einsatzorte stehen in `docs/motion.md`.
/// Bei „Bewegung reduzieren“ `nil` übergeben: `withAnimation(reduceMotion ? nil : Motion.standard) { … }`.
public enum Motion {
    /// Kleine Rückmeldung auf einen Tipp, z. B. ein Häkchen.
    public static let quick = Animation.snappy(duration: 0.2)
    /// Zustands- und Seitenwechsel.
    public static let standard = Animation.snappy(duration: 0.3)
}

public enum MotionDirection: Sendable {
    case forward, backward
}

extension View {
    /// Neuer Inhalt kommt aus der Blätterrichtung, alter blendet nur aus. Mit `.id` in einem `ZStack` verwenden:
    /// `page.id(index).directionalTransition(direction)`, Wechsel in `withAnimation`.
    /// Bei „Bewegung reduzieren“ wird nur überblendet.
    public func directionalTransition(_ direction: MotionDirection) -> some View {
        transition(DirectionalTransition(direction: direction))
    }

    /// Ziffern rollen, sobald sich `trigger` ändert. Bei „Bewegung reduzieren“ wechseln sie ohne Bewegung.
    public func rollingNumber(trigger: some Equatable, countsDown: Bool = false) -> some View {
        modifier(RollingNumber(trigger: trigger, contentTransition: .numericText(countsDown: countsDown)))
    }
}

private struct DirectionalTransition: Transition {
    let direction: MotionDirection

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(DirectionalEffect(direction: direction, phase: phase))
    }
}

private struct DirectionalEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let direction: MotionDirection
    let phase: TransitionPhase

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .opacity(phase.isIdentity ? 1 : 0)
            // Die alte Seite liegt beim Ausblenden noch über oder unter der neuen.
            .allowsHitTesting(phase != .didDisappear)
            .accessibilityHidden(phase == .didDisappear)
    }

    /// Nur beim Erscheinen: Eine verschwindende View kennt noch die Richtung des vorigen Wechsels.
    private var offset: CGFloat {
        guard phase == .willAppear, !reduceMotion else { return 0 }
        return direction == .forward ? 40 : -40
    }
}

struct RollingNumber<Trigger: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trigger: Trigger
    let contentTransition: ContentTransition

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .identity : contentTransition)
            .animation(reduceMotion ? nil : Motion.standard, value: trigger)
    }
}

#Preview {
    @Previewable @State var page = 1
    @Previewable @State var direction = MotionDirection.forward
    VStack(spacing: Spacing.xLarge) {
        ZStack {
            Text("Seite \(page)")
                .font(AppFont.screenTitle)
                .id(page)
                .directionalTransition(direction)
        }
        Text("\(page * 50) g")
            .rollingNumber(trigger: page)
        HStack {
            Button("Zurück") {
                direction = .backward
                withAnimation(Motion.standard) { page -= 1 }
            }
            Button("Weiter") {
                direction = .forward
                withAnimation(Motion.standard) { page += 1 }
            }
        }
    }
}
