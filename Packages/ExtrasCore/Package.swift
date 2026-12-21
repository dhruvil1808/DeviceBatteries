// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ExtrasCore",
    platforms: [.macOS("15.0")],
    products: [.library(name: "ExtrasCore", targets: ["ExtrasCore"])],
    targets: [
        .target(name: "ExtrasCore"),
        .testTarget(name: "ExtrasCoreTests", dependencies: ["ExtrasCore"]),
    ]
)
