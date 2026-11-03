// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DictidyCore",
    platforms: [.macOS(.v13), .iOS("18.4")],
    products: [.library(name: "DictidyCore", targets: ["DictidyCore"])],
    targets: [
        .target(name: "DictidyCore", path: "Shared/Core"),
        .testTarget(name: "DictidyCoreTests", dependencies: ["DictidyCore"], path: "Tests")
    ],
    swiftLanguageModes: [.v5]
)
