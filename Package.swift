// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BananaUI",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "BananaUI", targets: ["BananaUI"])],
    targets: [
        .target(name: "BananaUI"),
        .testTarget(name: "BananaUITests", dependencies: ["BananaUI"])
    ]
)
