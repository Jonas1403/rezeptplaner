import SwiftUI
import UIKit

extension View {
    /// Das Display bleibt an, solange die Ansicht sichtbar ist.
    func keepScreenOn() -> some View {
        modifier(KeepScreenOnModifier())
    }
}

private struct KeepScreenOnModifier: ViewModifier {
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { ScreenOnRequests.add(id) }
            .onDisappear { ScreenOnRequests.remove(id) }
    }
}

/// Merkt sich, welche Ansichten das Display brauchen. So setzt das Verschwinden einer Ansicht
/// die Einstellung nicht zurück, während die nächste schon sichtbar ist.
@MainActor
private enum ScreenOnRequests {
    private static var ids: Set<UUID> = []

    static func add(_ id: UUID) {
        ids.insert(id)
        apply()
    }

    static func remove(_ id: UUID) {
        ids.remove(id)
        apply()
    }

    private static func apply() {
        UIApplication.shared.isIdleTimerDisabled = !ids.isEmpty
    }
}
