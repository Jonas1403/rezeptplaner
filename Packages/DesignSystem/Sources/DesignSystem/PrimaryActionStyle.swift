import SwiftUI

extension View {
    /// Stil für die wichtigste Aktion eines Screens. Höchstens ein bis zwei pro Ansicht.
    public func primaryActionStyle() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(AppColor.accentFill)
    }
}

#Preview {
    Button("Kochen starten", systemImage: "play.fill") {}
        .primaryActionStyle()
}
