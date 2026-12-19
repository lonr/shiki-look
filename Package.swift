// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ShikiLook",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ShikiLookCore", targets: ["ShikiLookCore"]),
        .executable(name: "ShikiLookApp", targets: ["ShikiLookApp"]),
    ],
    targets: [
        .target(
            name: "ShikiLookCore",
            path: "Sources/ShikiLookCore"
        ),
        .executableTarget(
            name: "ShikiLookApp",
            dependencies: ["ShikiLookCore"],
            path: "Sources/ShikiLookApp"
        ),
        .testTarget(
            name: "ShikiLookCoreTests",
            dependencies: ["ShikiLookCore"],
            path: "Tests/ShikiLookCoreTests"
        ),
    ]
)
