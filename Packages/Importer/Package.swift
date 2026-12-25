// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Importer",
    platforms: [.iOS(.v26)],
    products: [.library(name: "Importer", targets: ["Importer"])],
    dependencies: [.package(path: "../Core"), .package(path: "../DesignSystem")],
    targets: [
        .target(name: "Importer", dependencies: ["Core", "DesignSystem"]),
        .testTarget(name: "ImporterTests", dependencies: ["Importer", "Core"]),
    ]
)
