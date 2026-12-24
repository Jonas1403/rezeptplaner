import SwiftUI

extension View {
    /// Stil für die wichtigste Aktion eines Screens. Höchstens ein bis zwei pro Ansicht.
    public func primaryActionStyle() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(AppColor.accentFill)
            .labelStyle(PrimaryActionLabelStyle())
    }
}

/// In einer `List` färbt der Standardstil das Symbol in der Akzentfarbe, auf `accentFill` wäre es unsichtbar.
private struct PrimaryActionLabelStyle: LabelStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.small) {
            configuration.icon
                .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            configuration.title
        }
    }
}

#Preview {
    List {
        Button("Kochen starten", systemImage: "play.fill") {}
            .primaryActionStyle()
    }
    .tint(AppColor.accent)
}
