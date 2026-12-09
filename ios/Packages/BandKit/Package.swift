// swift-tools-version: 6.0
// Platform-independent logic of the app: protocol, sync flow, storage format.
// No Apple-only frameworks, so it builds and tests on Linux (scripts/swift-test.sh).
import PackageDescription

let package = Package(
    name: "BandKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "BandKit", targets: ["BandKit"]),
    ],
    targets: [
        .target(name: "BandKit"),
        .testTarget(name: "BandKitTests", dependencies: ["BandKit"]),
    ]
)
