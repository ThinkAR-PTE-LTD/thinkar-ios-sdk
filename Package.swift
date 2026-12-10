// swift-tools-version: 5.9
//
// ThinkARKit 2.0.1: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.1/ThinkARKit.xcframework.zip", checksum: "eb8e340612abdc10dd13d4c18a7dac9b7d01beb540b68eaad3dca158ebd62d5d"),
    ]
)
