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
            Label {
                // In einer Listenzeile wird der Titel bei großer Schrift sonst abgeschnitten.
                Text(title).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
        } description: {
            Text(message)
                .foregroundStyle(AppColor.secondaryText)
        } actions: {
            Button(retryTitle, action: retry)
                .primaryActionStyle()
        }
    }
}

#Preview {
    ErrorState(message: "Die Seite konnte nicht geladen werden. Prüfe deine Internetverbindung.") {}
}
