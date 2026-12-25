import SwiftUI

public struct EmptyState: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounceCount = 0
    private let title: String
    private let systemImage: String
    private let message: String
    private let actionTitle: String?
    private let action: () -> Void
    private let bouncesOnAppear: Bool

    public init(_ title: String, systemImage: String, message: String) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.actionTitle = nil
        self.action = {}
        self.bouncesOnAppear = false
    }

    /// - Parameter bouncesOnAppear: Symbol federt beim Erscheinen einmal. Nur für einen Abschluss, nicht für leere Listen.
    public init(
        _ title: String,
        systemImage: String,
        message: String,
        actionTitle: String,
        bouncesOnAppear: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
        self.bouncesOnAppear = bouncesOnAppear
    }

    public var body: some View {
        ContentUnavailableView {
            Label {
                // In einer Listenzeile wird der Titel bei großer Schrift sonst abgeschnitten.
                Text(title).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: systemImage)
                    .symbolEffect(.bounce, value: bounceCount)
            }
        } description: {
            Text(message)
                .foregroundStyle(AppColor.secondaryText)
        } actions: {
            if let actionTitle {
                Button(actionTitle, action: action)
                    .primaryActionStyle()
            }
        }
        .onAppear {
            if bouncesOnAppear, !reduceMotion { bounceCount += 1 }
        }
    }
}

#Preview("Ohne Aktion") {
    EmptyState("Einkaufsliste", systemImage: "cart", message: "Die Liste ist leer.")
}

#Preview("Mit Aktion") {
    EmptyState(
        "Noch keine Rezepte",
        systemImage: "book",
        message: "Füge dein erstes Rezept hinzu.",
        actionTitle: "Rezept hinzufügen"
    ) {}
}
