// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Everything",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Everything",
            dependencies: [],
            path: "Everything",
            exclude: [
                "Renderer/ShaderTypes.h",
                "Renderer/Everything-Bridging-Header.h",
                "Shaders/Shaders.metal",
                "Resources/README.md",
                "Resources/Info.plist"
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("ModelIO"),
                .linkedFramework("Network"),
                .linkedFramework("Security")
            ]
        ),
        .testTarget(
            name: "EverythingTests",
            dependencies: ["Everything"],
            path: "Tests/EverythingTests"
        )
    ]
)
