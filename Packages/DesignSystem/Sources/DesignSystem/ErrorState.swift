import SwiftUI

public struct ErrorState: View {
    private let title: String
    private let message: String
    private let retryTitle: String
    private let retry: () -> Void

    public init(
        _ title: String = "Etwas ist schiefgelaufen",
        message: String,
        retryTitle: String = "Erneut versuchen",
        retry: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.retry = retry
    }

    public var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button(retryTitle, action: retry)
                .primaryActionStyle()
        }
    }
}

#Preview {
    ErrorState(message: "Die Seite konnte nicht geladen werden. Prüfe deine Internetverbindung.") {}
}
