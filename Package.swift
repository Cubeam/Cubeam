// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Cubeam",
    platforms: [.macOS(.v15)],
    products: [.library(name: "CubeamCore", targets: ["CubeamCore"])],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.1")],
    targets: [
        .target(name: "CubeamCore", linkerSettings: [.linkedLibrary("AppleArchive")]),
        .executableTarget(
            name: "Cubeam",
            dependencies: ["CubeamCore", .product(name: "Sparkle", package: "Sparkle")],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                                          // The menu bar app sits in Contents/Library/LoginItems and shares the framework.
                                          "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../../../../../Frameworks"])]),
        // Runs once after an update from 0.23.0 or older, see `MoveIn`.
        .executableTarget(name: "MoveInHelper"),
        .testTarget(name: "CubeamCoreTests", dependencies: ["CubeamCore"]),
        .testTarget(name: "CubeamTests", dependencies: ["Cubeam", .product(name: "Sparkle", package: "Sparkle")]),
    ],
    swiftLanguageModes: [.v6]
)
