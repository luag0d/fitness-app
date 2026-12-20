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
        // On Apple platforms the SDK module SQLite3 is used; on Linux this system library.
        .systemLibrary(name: "CSQLite", path: "Sources/CSQLite"),
        // zlib for gzip exports, on all platforms.
        .systemLibrary(name: "CZlib", path: "Sources/CZlib"),
        .target(
            name: "BandKit",
            dependencies: [
                .target(name: "CSQLite", condition: .when(platforms: [.linux])),
                "CZlib",
            ]
        ),
        // Feld-Check der Rohdaten aus einem Export, nur für den PC (scripts/feldcheck.sh).
        .executableTarget(name: "fieldcheck", dependencies: ["BandKit"]),
        // Sleep check of own nights against notes, PC only (scripts/schlafcheck.sh).
        .executableTarget(name: "sleepcheck", dependencies: ["BandKit"]),
        .testTarget(name: "BandKitTests", dependencies: [
            "BandKit",
            "CZlib",
            .target(name: "CSQLite", condition: .when(platforms: [.linux])),
        ]),
    ]
)
