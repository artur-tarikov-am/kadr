// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "pictures",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../../KadrKit")],
    targets: [
        .executableTarget(name: "pictures", dependencies: ["KadrKit"], swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
