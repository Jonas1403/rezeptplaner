import CoreGraphics

/// Abstände in Punkt.
public enum Spacing {
    public static let xSmall: CGFloat = 4
    public static let small: CGFloat = 8
    public static let medium: CGFloat = 12
    public static let large: CGFloat = 16
    public static let xLarge: CGFloat = 24
    public static let xxLarge: CGFloat = 32
}

public enum Radius {
    public static let small: CGFloat = 8
    public static let card: CGFloat = 16
}

public enum TapTarget {
    /// Kleinste Kantenlänge einer Tippfläche laut HIG.
    public static let minimum: CGFloat = 44
}
