// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DictidyCore",
    platforms: [
        // Matches macOS whisper.cpp XCFramework floor and iOS ExtensionKit TranslationUIProvider floor.
        .macOS("13.3"),
        .iOS("18.4")
    ],
    products: [
        .library(name: "DictidyCore", targets: ["DictidyCore"])
    ],
    targets: [
        .target(
            name: "DictidyCore",
            path: "Sources/DictidyCore"
        ),
        .testTarget(
            name: "DictidyCoreTests",
            dependencies: ["DictidyCore"],
            path: "Tests/DictidyCoreTests"
        )
    ]
)
