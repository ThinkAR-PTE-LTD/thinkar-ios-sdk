// swift-tools-version: 5.9
//
// ThinkARKit 2.0.0: the iOS SDK for ThinkAR glasses. Written by the
// release (scripts/release.sh in the ThinkAR monorepo); do not edit here.
import PackageDescription

let package = Package(
    name: "ThinkARKit",
    platforms: [.iOS("16.4")],
    products: [
        .library(name: "ThinkARKit", targets: ["ThinkARKit"]),
    ],
    targets: [
        .binaryTarget(name: "ThinkARKit", url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk/releases/download/2.0.0/ThinkARKit.xcframework.zip", checksum: "61cae1fef9ad9069976ed54dcdc71041a8a44d430dbfee54ee19453b1150bb32"),
    ]
)
