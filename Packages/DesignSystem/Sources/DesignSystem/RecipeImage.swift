import ImageIO
import SwiftUI
import UIKit

/// Rezeptbild oder Platzhalter. Füllt den angebotenen Platz; Größe gibt der Aufrufer per `.frame` oder `.aspectRatio` vor.
/// Dekorativ und daher für VoiceOver ausgeblendet.
public struct RecipeImage: View {
    private let data: Data?
    private let maxPixelSize: Int
    @State private var image: UIImage?

    public init(data: Data?, maxPixelSize: Int = 1200) {
        self.data = data
        self.maxPixelSize = maxPixelSize
    }

    public var body: some View {
        LinearGradient(
            colors: [AppColor.placeholderTop, AppColor.placeholderBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "fork.knife")
                    .font(.largeTitle)
                    .foregroundStyle(AppColor.placeholderSymbol)
                    // Dekoration: soll kleine Bilder bei großer Schrift nicht sprengen.
                    .dynamicTypeSize(.large)
            }
        }
        .clipped()
        .contentShape(Rectangle())
        .accessibilityHidden(true)
        .task(id: data) {
            guard let data else {
                image = nil
                return
            }
            let thumbnail = await ImageDecoder.thumbnail(from: data, maxPixelSize: maxPixelSize)
            if !Task.isCancelled { image = thumbnail }
        }
    }
}

private enum ImageDecoder {
    /// Verkleinert beim Dekodieren, damit große Fotos beim Scrollen weder Speicher noch Main Thread belasten.
    @concurrent
    static func thumbnail(from data: Data, maxPixelSize: Int) async -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage: image)
    }
}

#Preview {
    RecipeImage(data: nil)
        .frame(height: 200)
}
