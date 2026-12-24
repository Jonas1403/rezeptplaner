import SwiftUI

public struct LoadingState: View {
    private let message: String

    public init(_ message: String = "Wird geladen …") {
        self.message = message
    }

    public var body: some View {
        ProgressView {
            Text(message)
                .multilineTextAlignment(.center)
        }
        .controlSize(.large)
        .padding(Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    LoadingState("Rezept wird gelesen …")
}
