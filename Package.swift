// swift-tools-version: 5.9
//
// ThinkARKit 2.0.4: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.4/ThinkARKit.xcframework.zip", checksum: "ff569c9a4ef1f0fddb5f8351dfbe6afa9c5c75a25717452dfd7877c47f401feb"),
    ]
)
