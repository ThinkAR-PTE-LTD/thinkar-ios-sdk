// swift-tools-version: 5.9
//
// ThinkARKit 2.0.5: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.5/ThinkARKit.xcframework.zip", checksum: "db746da63aa03c439ba4b77047bc95ada47aa2042b27e1e60f4f565135cc706c"),
    ]
)
