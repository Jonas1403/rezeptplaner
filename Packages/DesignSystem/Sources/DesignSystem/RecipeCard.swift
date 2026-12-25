import SwiftUI

/// Kurze Angabe mit Symbol, z. B. „25 Min.“ mit `clock`.
public struct MetadataItem: Hashable, Sendable {
    public let text: String
    public let systemImage: String
    /// Vorgelesener Text, falls `text` abgekürzt ist, z. B. „25 Minuten“.
    public let accessibilityLabel: String

    public init(_ text: String, systemImage: String, accessibilityLabel: String? = nil) {
        self.text = text
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel ?? text
    }
}

/// Reine Darstellung. Zum Antippen in `NavigationLink` oder `Button` mit `.buttonStyle(.plain)` setzen.
public struct RecipeCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let title: String
    private let subtitle: String?
    private let metadata: [MetadataItem]
    private let imageData: Data?

    public init(title: String, subtitle: String? = nil, metadata: [MetadataItem] = [], imageData: Data? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.metadata = metadata
        self.imageData = imageData
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeImage(data: imageData)
                .aspectRatio(16 / 9, contentMode: .fit)
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(title)
                    .font(AppFont.cardTitle)
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                if let subtitle {
                    Text(subtitle)
                        .font(AppFont.metadata)
                        .foregroundStyle(AppColor.secondaryText)
                }
                if !metadata.isEmpty {
                    metadataLayout {
                        ForEach(metadata, id: \.self) { item in
                            Label(item.text, systemImage: item.systemImage)
                        }
                    }
                    .font(AppFont.metadata)
                    .foregroundStyle(AppColor.secondaryText)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(Spacing.large)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(AppColor.surface)
        .clipShape(shape)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
    }

    private var metadataLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xSmall))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
    }

    private var spokenText: String {
        var parts = [title]
        if let subtitle { parts.append(subtitle) }
        parts += metadata.map(\.accessibilityLabel)
        return parts.joined(separator: ", ")
    }
}

#Preview {
    ScrollView {
        VStack(spacing: Spacing.large) {
            RecipeCard(
                title: "Linsensuppe mit Zitrone",
                subtitle: "Eigenes Rezept",
                metadata: [
                    MetadataItem("35 Min.", systemImage: "clock", accessibilityLabel: "35 Minuten"),
                    MetadataItem("4 Portionen", systemImage: "person.2")
                ]
            )
            RecipeCard(title: "Haferkekse")
        }
        .padding(Spacing.large)
    }
    .background(AppColor.background)
}
