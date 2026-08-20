// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Valoric",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: [
        .library(name: "ValoricKernel", targets: ["ValoricKernel"]),
        .library(name: "ValoricIR", targets: ["ValoricIR"]),
        .library(name: "ValoricGUI", targets: ["ValoricGUI"]),
        .library(name: "ValoricServer", targets: ["ValoricServer"]),
        .library(name: "ValoricIntents", targets: ["ValoricIntents"]),
        .library(name: "ValoricStore", targets: ["ValoricStore"]),
        .library(name: "ValoricTemplates", targets: ["ValoricTemplates"]),
        .library(name: "ValoricMCP", targets: ["ValoricMCP"]),
        .executable(name: "valoric", targets: ["ValoricCLI"]),
        .executable(name: "Valoric", targets: ["ValoricApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/vapor/vapor.git", from: "4.89.0"),
        .package(url: "https://github.com/vapor/leaf.git", from: "4.3.0"),
        .package(url: "https://github.com/apple/swift-collections.git", from: "1.1.0"),
    ],
    targets: [
        // Kernel: cross-platform, zero dependencies
        .target(
            name: "ValoricKernel",
            path: "Sources/ValoricKernel"
        ),
        .testTarget(
            name: "ValoricKernelTests",
            dependencies: ["ValoricKernel", "ValoricIR"],
            path: "Tests/ValoricKernelTests"
        ),

        // IR: document model, depends on Kernel
        .target(
            name: "ValoricIR",
            dependencies: ["ValoricKernel"],
            path: "Sources/ValoricIR"
        ),
        .testTarget(
            name: "ValoricIRTests",
            dependencies: ["ValoricIR"],
            path: "Tests/ValoricIRTests"
        ),

        // FissionAI: cross-platform constraint layout engine
        .target(
            name: "FissionAI",
            dependencies: [
                "ValoricIR",
                .product(name: "Collections", package: "swift-collections"),
            ],
            path: "Sources/FissionAI"
        ),
        .testTarget(
            name: "FissionAITests",
            dependencies: ["FissionAI"],
            path: "Tests/FissionAITests"
        ),

        // GUI library: SwiftUI views (excludes the app entry point)
        .target(
            name: "ValoricGUI",
            dependencies: ["ValoricIR", "FissionAI"],
            path: "Sources/ValoricGUI"
        ),
        .executableTarget(
            name: "ValoricApp",
            dependencies: ["ValoricGUI"],
            path: "Sources/ValoricApp"
        ),
        .testTarget(
            name: "ValoricGUITests",
            dependencies: ["ValoricIR"],
            path: "Tests/ValoricGUITests"
        ),

        // Server: Vapor relay
        .target(
            name: "ValoricServer",
            dependencies: [
                "ValoricKernel", "ValoricIR", "FissionAI",
                .product(name: "Vapor", package: "vapor"),
                .product(name: "Leaf", package: "leaf"),
            ],
            path: "Sources/ValoricServer"
        ),

        // Intents: App Intents generation
        .target(
            name: "ValoricIntents",
            dependencies: ["ValoricIR"],
            path: "Sources/ValoricIntents"
        ),
        .testTarget(
            name: "ValoricIntentsTests",
            dependencies: ["ValoricIR", "ValoricIntents"],
            path: "Tests/ValoricIntentsTests"
        ),

        // Store: StoreKit 2 B2B generation
        .target(
            name: "ValoricStore",
            dependencies: ["ValoricIR"],
            path: "Sources/ValoricStore"
        ),
        .testTarget(
            name: "ValoricStoreTests",
            dependencies: ["ValoricIR", "ValoricStore"],
            path: "Tests/ValoricStoreTests"
        ),

        // Templates: app starters
        .target(
            name: "ValoricTemplates",
            dependencies: ["ValoricIR"],
            path: "Sources/ValoricTemplates"
        ),
        .testTarget(
            name: "ValoricTemplatesTests",
            dependencies: ["ValoricIR", "ValoricTemplates"],
            path: "Tests/ValoricTemplatesTests"
        ),

        // MCP: Model Context Protocol server
        .target(
            name: "ValoricMCP",
            dependencies: ["ValoricKernel", "ValoricIR", "ValoricIntents", "ValoricStore", "ValoricTemplates"],
            path: "Sources/ValoricMCP"
        ),
        .testTarget(
            name: "ValoricMCPTests",
            dependencies: ["ValoricMCP"],
            path: "Tests/ValoricMCPTests"
        ),

        // CLI: entry point (headless — no GUI dependency)
        .executableTarget(
            name: "ValoricCLI",
            dependencies: [
                "ValoricKernel", "ValoricIR", "ValoricServer", "ValoricIntents",
                "ValoricStore", "ValoricTemplates", "ValoricMCP",
            ],
            path: "Sources/ValoricCLI"
        ),
    ]
)
