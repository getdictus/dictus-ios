// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DictusCore",
    platforms: [.iOS(.v17), .macOS("26.0")],
    products: [
        .library(name: "DictusCore", targets: ["DictusCore"]),
        .executable(name: "polish-harness", targets: ["polish-harness"]),
        .executable(name: "adaptive-touch-status", targets: ["adaptive-touch-status"])
    ],
    targets: [
        // The emoji panel's search indexes (#1027): memory-mapped at run time, so their pages
        // stay clean and do not count against the keyboard extension's memory limit (~177 MB measured on iPhone 15 Pro Max (#992), varies by device). Copied as files,
        // not processed, so they keep the exact bytes `EmojiLibrary` searches in place. The
        // folder must not be called "Resources": in a flat iOS bundle codesign then takes the
        // bundle for a macOS one and refuses it ("bundle format unrecognized").
        .target(
            name: "DictusCore",
            path: "Sources/DictusCore",
            resources: [.copy("Emoji/EmojiIndex")]
        ),
        // The #570 / #581 fidelity scorers: proposition recall, person and stance,
        // order, and speaker-state fabrication. Deterministic and model-free.
        //
        // WHY its own target rather than a folder in DictusCore or a file in the
        // harness. It is measurement code, not product code, so it has no business
        // shipping inside the keyboard extension's memory limit (~177 MB measured on iPhone 15 Pro Max (#992), varies by device) — but the harness is a
        // macOS-only executable and a test target cannot import one without breaking
        // the iOS Simulator destination `swift test` also runs on (#301). A plain
        // library both can depend on is the only shape that is testable AND absent
        // from the app. Nothing links it into DictusApp or DictusKeyboard.
        .target(name: "PolishFidelity", dependencies: ["DictusCore"], path: "Sources/PolishFidelity"),
        // Off-device polish eval harness (macOS only — needs Apple Intelligence).
        // Runs the REAL pipeline (PolishPipeline + AppleFoundationModelsPolishEngine)
        // on text fixtures, sharing one source of truth with the app. Not built by
        // the iOS app. `swift test` (and so CI, #534) compiles it but never runs it;
        // run it locally on a Mac with Apple Intelligence enabled.
        .executableTarget(
            name: "polish-harness",
            dependencies: ["DictusCore", "PolishFidelity"],
            path: "Sources/polish-harness",
            // Undeclared, SwiftPM warns "unhandled file" and that warning is the
            // first line of every committed capture in docs/research/.
            exclude: ["README.md"],
            resources: [.copy("fixtures")]
        ),
        // Decodes an Adaptive touch file exported from a Debug build (#1081) and prints the
        // summary the keyboard logs. Measurement code: nothing links it into the app.
        .executableTarget(
            name: "adaptive-touch-status",
            dependencies: ["DictusCore"],
            path: "Sources/adaptive-touch-status"
        ),
        .testTarget(
            name: "DictusCoreTests",
            dependencies: ["DictusCore", "PolishFidelity"],
            path: "Tests/DictusCoreTests",
            resources: [.copy("Fixtures")]
        )
    ]
)
