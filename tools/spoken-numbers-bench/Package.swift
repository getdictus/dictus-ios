// swift-tools-version: 5.9
import PackageDescription

// Exact pin: the FluidAudio version DictusApp resolves today, so the bench decodes with the
// same engines the app ships (#1068). No WhisperKit: the bench covers Parakeet and Nemotron.
let package = Package(
    name: "spoken-numbers-bench",
    platforms: [.macOS("26.0")],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.15.8"),
        .package(path: "../../DictusCore")
    ],
    targets: [
        .executableTarget(
            name: "spoken-numbers-bench",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "DictusCore", package: "DictusCore")
            ]
        )
    ]
)
