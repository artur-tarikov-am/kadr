// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "KadrKit",
    platforms: [.macOS(.v15)],
    products: [.library(name: "KadrKit", targets: ["KadrKit"])],
    targets: [
        .target(name: "KadrKit"),
        .testTarget(name: "KadrKitTests", dependencies: ["KadrKit"]),
    ]
)
