// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DropShelf",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "DropShelf", targets: ["DropShelf"]),
    ],
    targets: [
        .target(name: "DropShelf"),
        .testTarget(name: "DropShelfTests", dependencies: ["DropShelf"]),
    ]
)
