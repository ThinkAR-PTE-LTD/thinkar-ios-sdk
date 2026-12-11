// swift-tools-version: 5.9
//
// ThinkARKit 2.0.2: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.2/ThinkARKit.xcframework.zip", checksum: "584b7fec5b8ff851ef28dfac1762f159cf2ee7373042e5254e8acd1014b04819"),
    ]
)
