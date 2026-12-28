// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Ato",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "AtoApp", targets: ["AtoApp"]),
        .executable(name: "AtoStatusline", targets: ["AtoStatusline"]),
        .executable(name: "AtoBudgetHook", targets: ["AtoBudgetHook"]),
        .executable(name: "ato", targets: ["AtoCLI"]),
        .executable(name: "AtoWidget", targets: ["AtoWidget"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0")
    ],
    targets: [
        .target(name: "AtoCore", resources: [.copy("Resources")]),
        .executableTarget(name: "AtoApp", dependencies: [
            "AtoCore",
            .product(name: "Sparkle", package: "Sparkle")
        ]),
        .executableTarget(name: "AtoStatusline", dependencies: ["AtoCore"]),
        .executableTarget(name: "AtoBudgetHook", dependencies: ["AtoCore"]),
        .executableTarget(name: "AtoCLI", dependencies: ["AtoCore"]),
        .executableTarget(name: "WidgetPreview", dependencies: ["AtoCore"], path: "Tools/WidgetPreview"),
        .executableTarget(name: "IconAssets", path: "Tools/IconAssets"),
        .executableTarget(
            name: "AtoWidget", dependencies: ["AtoCore"],
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-application_extension", "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]
        ),
        .testTarget(name: "AtoTests", dependencies: ["AtoApp", "AtoCore", "AtoCLI"])
    ]
)
