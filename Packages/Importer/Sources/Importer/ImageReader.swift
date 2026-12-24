import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// Texterkennung und Verkleinern von Bildern.
enum ImageReader {
    static func recognizeText(in data: Data) async throws -> String {
        // Lange Screenshots behalten genug Auflösung, sehr große Fotos werden begrenzt.
        guard let image = decode(data, maxPixels: 6000) else { throw ImportError.unreadableImage }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["de-DE", "en-US"]
        request.usesLanguageCorrection = true
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        } catch {
            throw ImportError.unreadableImage
        }
        let lines = (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first.map { RecognizedLine(text: $0.string, frame: observation.boundingBox) }
        }
        return RecognizedLine.joinedText(lines)
    }

    /// JPEG mit begrenzter Kantenlänge für die Ablage beim Rezept, `nil` bei unlesbaren Daten.
    static func thumbnail(from data: Data) -> Data? {
        guard let image = decode(data, maxPixels: 1600) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    /// Dekodiert mit der im Bild gespeicherten Ausrichtung.
    private static func decode(_ data: Data, maxPixels: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
