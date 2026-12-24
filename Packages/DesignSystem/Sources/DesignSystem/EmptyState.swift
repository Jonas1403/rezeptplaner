import SwiftUI

public struct EmptyState: View {
    private let title: String
    private let systemImage: String
    private let message: String
    private let actionTitle: String?
    private let action: () -> Void

    public init(_ title: String, systemImage: String, message: String) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.actionTitle = nil
        self.action = {}
    }

    public init(_ title: String, systemImage: String, message: String, actionTitle: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        ContentUnavailableView {
            Label {
                // In einer Listenzeile wird der Titel bei großer Schrift sonst abgeschnitten.
                Text(title).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: systemImage)
            }
        } description: {
            Text(message)
        } actions: {
            if let actionTitle {
                Button(actionTitle, action: action)
                    .primaryActionStyle()
            }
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
