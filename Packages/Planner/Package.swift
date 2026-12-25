// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Planner",
    platforms: [.iOS(.v26)],
    products: [.library(name: "Planner", targets: ["Planner"])],
    dependencies: [.package(path: "../Core"), .package(path: "../DesignSystem")],
    targets: [
        .target(name: "Planner", dependencies: ["Core", "DesignSystem"]),
        .testTarget(name: "PlannerTests", dependencies: ["Planner", "Core"]),
    ]
)
