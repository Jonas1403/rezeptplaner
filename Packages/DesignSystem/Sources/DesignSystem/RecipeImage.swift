import ImageIO
import SwiftUI
import UIKit

/// Rezeptbild oder Platzhalter. Füllt den angebotenen Platz; Größe gibt der Aufrufer per `.frame` oder `.aspectRatio` vor.
/// Dekorativ und daher für VoiceOver ausgeblendet.
public struct RecipeImage: View {
    private let data: Data?
    private let maxPixelSize: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
            // Aus dem Zwischenspeicher sofort: Beim Zoom von der Karte ins Detail blitzt sonst der Platzhalter auf.
            if let image = image ?? data.flatMap({ ThumbnailCache.image(for: $0, maxPixelSize: maxPixelSize) }) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                Image(systemName: "fork.knife")
                    .font(.largeTitle)
                    .foregroundStyle(AppColor.placeholderSymbol)
                    // Dekoration: soll kleine Bilder bei großer Schrift nicht sprengen.
                    .dynamicTypeSize(.large)
            }
        }
        .animation(reduceMotion ? nil : Motion.standard, value: image)
        .clipped()
        .contentShape(Rectangle())
        .accessibilityHidden(true)
        .task(id: data) {
            guard let data else {
                image = nil
                return
            }
            if let cached = ThumbnailCache.image(for: data, maxPixelSize: maxPixelSize) {
                image = cached
                return
            }
            let thumbnail = await ImageDecoder.thumbnail(from: data, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled else { return }
            image = thumbnail
            if let thumbnail { ThumbnailCache.store(thumbnail, for: data, maxPixelSize: maxPixelSize) }
        }
    }
}

@MainActor
private enum ThumbnailCache {
    private static let cache = {
        let cache = NSCache<NSArray, UIImage>()
        cache.countLimit = 20
        return cache
    }()

    static func image(for data: Data, maxPixelSize: Int) -> UIImage? {
        cache.object(forKey: key(data, maxPixelSize))
    }

    static func store(_ image: UIImage, for data: Data, maxPixelSize: Int) {
        cache.setObject(image, forKey: key(data, maxPixelSize))
    }

    private static func key(_ data: Data, _ maxPixelSize: Int) -> NSArray {
        [data as NSData, maxPixelSize as NSNumber]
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
