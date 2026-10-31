// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HarmonyDeck",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "HarmonyDeck", targets: ["HarmonyDeck"])
    ],
    targets: [
        .executableTarget(
            name: "HarmonyDeck",
            path: "Sources/HarmonyDeck",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
