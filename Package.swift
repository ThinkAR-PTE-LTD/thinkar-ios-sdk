// swift-tools-version: 5.9
//
// ThinkARKit 2.0.3: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.3/ThinkARKit.xcframework.zip", checksum: "b08263b7a93ea028588be68ccf81497e1685052c327ca48a7d2cddf121aa831e"),
    ]
)
