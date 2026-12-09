// swift-tools-version: 5.9
import PackageDescription

// Study tool for #1164, never shipped: nothing in Dictus.xcodeproj or CI references it.
//
// One binary per FluidAudio version, because a package resolves one version only:
// - FLUIDAUDIO_VERSION=0.15.8 (what DictusApp resolved before #1164) for the
//   before side of the Parakeet v3 and Nemotron upgrade check;
// - the default, 0.18.6 (what DictusApp resolves since #1164), the first release
//   with Cohere Transcribe 2.0 Nano (`CoherePipeline`, model `.transcribe2Nano`).
//   It defines COHERE.
// WhisperKit is pinned to the app's 0.18.0 in both.
import Foundation

let fluidAudioVersion = Context.environment["FLUIDAUDIO_VERSION"] ?? "0.18.6"
let hasCohere = fluidAudioVersion.compare("0.18.6", options: .numeric) != .orderedAscending

let package = Package(
    name: "stt-model-bench",
    platforms: [.macOS("26.0")],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", exact: "0.18.0"),
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: Version(stringLiteral: fluidAudioVersion)),
        .package(path: "../../DictusCore")
    ],
    targets: [
        .executableTarget(
            name: "stt-model-bench",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit"),
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "DictusCore", package: "DictusCore")
            ],
            swiftSettings: hasCohere ? [.define("COHERE")] : []
        )
    ]
)
