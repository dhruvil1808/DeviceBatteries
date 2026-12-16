// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BatteryCore",
    platforms: [.macOS(.v15), .iOS(.v18), .watchOS(.v11)],
    products: [.library(name: "BatteryCore", targets: ["BatteryCore"])],
    targets: [
        .target(name: "BatteryCore"),
        .testTarget(name: "BatteryCoreTests", dependencies: ["BatteryCore"],
                    resources: [.copy("Fixtures")]),
    ]
)
