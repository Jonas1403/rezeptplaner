// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CookMode",
    platforms: [.iOS(.v26)],
    products: [.library(name: "CookMode", targets: ["CookMode"])],
    dependencies: [.package(path: "../Core"), .package(path: "../DesignSystem")],
    targets: [
        .target(name: "CookMode", dependencies: ["Core", "DesignSystem"]),
        .testTarget(name: "CookModeTests", dependencies: ["CookMode", "Core"]),
    ]
)
