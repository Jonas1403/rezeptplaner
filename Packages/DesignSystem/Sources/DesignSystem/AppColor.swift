import SwiftUI
import UIKit

/// Semantische Farben. Wo möglich Systemfarben; eigene Farben haben Varianten für Hell, Dunkel und „Kontrast erhöhen“.
public enum AppColor {
    /// Interaktive Elemente, z. B. als `.tint`. Nicht für Text verwenden, der nicht antippbar ist.
    public static let accent = dynamic(light: 0xA33015, dark: 0xFF9270, lightHighContrast: 0x8A2610, darkHighContrast: 0xFFB59E)
    /// Fläche hinter weißer Schrift, z. B. auffällige Buttons. In Hell und Dunkel dunkel genug für Weiß.
    public static let accentFill = dynamic(light: 0xA33015, dark: 0xA33015, lightHighContrast: 0x8A2610, darkHighContrast: 0x8A2610)

    public static let success = dynamic(light: 0x1F7A3D, dark: 0x5FD38A, lightHighContrast: 0x145529, darkHighContrast: 0x9BE8B6)
    public static let warning = dynamic(light: 0x8F5200, dark: 0xFFB84D, lightHighContrast: 0x663A00, darkHighContrast: 0xFFD394)

    /// Nebentext, der gut lesbar sein muss, z. B. Mengen. Mindestens 5:1, `.secondary` erreicht in Hell nur etwa 3,7:1.
    public static let secondaryText = dynamic(light: 0x5E5E63, dark: 0xAEAEB2, lightHighContrast: 0x3C3C43, darkHighContrast: 0xD1D1D6)

    /// Hintergrund eines Screens mit Karten.
    public static let background = Color(uiColor: .systemGroupedBackground)
    /// Fläche von Karten auf `background`.
    public static let surface = Color(uiColor: .secondarySystemGroupedBackground)

    static let placeholderTop = dynamic(light: 0xFBE9DF, dark: 0x4A3329, lightHighContrast: 0xFBE9DF, darkHighContrast: 0x4A3329)
    static let placeholderBottom = dynamic(light: 0xF3D3C2, dark: 0x3B2A23, lightHighContrast: 0xF3D3C2, darkHighContrast: 0x3B2A23)
    static let placeholderSymbol = dynamic(light: 0x9A5B3F, dark: 0xE3AE96, lightHighContrast: 0x6E3B25, darkHighContrast: 0xFFD5C2)

    private static func dynamic(light: UInt32, dark: UInt32, lightHighContrast: UInt32, darkHighContrast: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark {
                return uiColor(highContrast ? darkHighContrast : dark)
            }
            return uiColor(highContrast ? lightHighContrast : light)
        })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
