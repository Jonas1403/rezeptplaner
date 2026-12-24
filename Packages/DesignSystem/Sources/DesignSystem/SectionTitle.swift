import SwiftUI

/// Überschrift eines Listenabschnitts, für den `header` einer `Section`.
public struct SectionTitle: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(AppFont.sectionTitle)
            // `.primary` wäre hier relativ zur grauen Kopfzeilenfarbe der Liste.
            .foregroundStyle(Color.primary)
            .textCase(nil)
    }
}

#Preview {
    List {
        Section {
            Text("Rote Linsen")
        } header: {
            SectionTitle("Zutaten")
        }
    }
}
