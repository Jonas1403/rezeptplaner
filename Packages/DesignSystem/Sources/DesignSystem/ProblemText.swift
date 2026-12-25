import SwiftUI

/// Hinweis auf eine fehlende oder ungültige Eingabe, direkt beim betroffenen Feld.
public struct ProblemText: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.footnote)
            .foregroundStyle(AppColor.warning)
    }
}

#Preview {
    ProblemText("Gib einen Titel ein, um zu speichern.")
}
