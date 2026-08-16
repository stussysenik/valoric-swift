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
        .executable(name: "valoric", targets: ["ValoricCLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/vapor/vapor.git", from: "4.89.0"),
        .package(url: "https://github.com/vapor/leaf.git", from: "4.3.0"),
    ],
    targets: [
        // ── Kernel: cross-platform, zero dependencies ──────────────────────
        .target(
            name: "ValoricKernel",
            path: "Sources/ValoricKernel"
        ),
        .testTarget(
            name: "ValoricKernelTests",
            dependencies: ["ValoricKernel", "ValoricIR"],
            path: "Tests/ValoricKernelTests"
        ),

        // ── IR: document model, depends on Kernel ──────────────────────────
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

        // ── GUI: SwiftUI, Apple platforms only ─────────────────────────────
        .target(
            name: "ValoricGUI",
            dependencies: ["ValoricIR"],
            path: "Sources/ValoricGUI"
        ),
        .testTarget(
            name: "ValoricGUITests",
            dependencies: ["ValoricIR"],
            path: "Tests/ValoricGUITests"
        ),

        // ── Server: Vapor relay ────────────────────────────────────────────
        .target(
            name: "ValoricServer",
            dependencies: [
                "ValoricKernel",
                .product(name: "Vapor", package: "vapor"),
                .product(name: "Leaf", package: "leaf"),
            ],
            path: "Sources/ValoricServer"
        ),

        // ── CLI: entry point ───────────────────────────────────────────────
        .executableTarget(
            name: "ValoricCLI",
            dependencies: ["ValoricKernel", "ValoricIR", "ValoricServer"],
            path: "Sources/ValoricCLI"
        ),
    ]
)
