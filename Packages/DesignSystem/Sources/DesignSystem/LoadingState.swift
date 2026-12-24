import SwiftUI

public struct LoadingState: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let message: String
    private let systemImage: String?

    /// - Parameter systemImage: Zeigt statt des Kreisels ein atmendes Symbol, das den Vorgang erklärt.
    ///   Bei „Bewegung reduzieren“ bleibt es beim Kreisel, ein stehendes Symbol sähe nach Stillstand aus.
    public init(_ message: String = "Wird geladen …", systemImage: String? = nil) {
        self.message = message
        self.systemImage = systemImage
    }

    public var body: some View {
        Group {
            if let systemImage, !reduceMotion {
                VStack(spacing: Spacing.medium) {
                    Image(systemName: systemImage)
                        .font(.largeTitle)
                        .foregroundStyle(AppColor.secondaryText)
                        .symbolEffect(.breathe)
                        .accessibilityHidden(true)
                    label
                }
            } else {
                ProgressView { label }
                    .controlSize(.large)
            }
        }
        .padding(Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var label: some View {
        Text(message)
            .foregroundStyle(AppColor.secondaryText)
            .multilineTextAlignment(.center)
    }
}

#Preview {
    LoadingState("Rezept wird gelesen …", systemImage: "text.viewfinder")
}
