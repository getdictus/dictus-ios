// DictusCore/Sources/DictusCore/KeyboardOrientation.swift
// Decides whether the keyboard is in landscape, and from which signal (#982).
import CoreGraphics

/// Whether the keyboard is in landscape, and which signal said so.
///
/// Before #982 the keyboard took landscape from `UIScreen.main.bounds` alone. On the
/// iPhone Duo that is the cover panel's screen (466×678 pt) even while the keyboard is
/// drawn on the inner panel, so inner landscape read as portrait: the number row,
/// which #331 keeps out of landscape, was drawn there, and the grid took the portrait
/// height. The keyboard's own window scene knows the orientation of the panel it is
/// actually on, so its answer comes first.
///
/// WHY the last scene answer comes second: a controller is not always in a window when
/// it is asked. After a rotation, iOS dismisses and re-presents the keyboard, and that
/// `viewWillAppear` runs with no window, after `viewWillTransition` already read the
/// scene correctly. Falling back to `UIScreen.main` there read the cover panel on the
/// Duo (portrait) and rebuilt the grid with the number row in the wide pose (#982,
/// measured in `docs/research/785-keyboard-iphone-duo/`). The last orientation a scene
/// gave is the newest true answer the keyboard has.
///
/// WHY the screen is still the last resort: before any scene was ever read (the first
/// `viewDidLoad` of the process) there is nothing else, and a scene can report
/// `.unknown`. That is exactly what was read before #982.
///
/// Hex (anomalyco/hex, MIT) keeps the same rule for its Duo posture: `syncPosture()`
/// returns without touching the posture when the view has no window
/// (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:424` at `5d1fcbe2`), so the
/// last posture a window gave stands. Same idea, no code taken.
///
/// Lives in DictusCore so the decision is unit-testable: the keyboard extension has
/// no test bundle. The UIKit side, which turns a `UIWindowScene` into
/// `sceneIsLandscape`, is `KeyboardSceneOrientation` in `DeviceContext.swift`.
public struct KeyboardOrientation: Equatable, Sendable {

    /// Which signal the answer came from. Logged on `computeKbHeight`, so a device
    /// capture says whether the scene was there to be read.
    public enum Source: String, Sendable {
        /// The keyboard's own window scene.
        case scene
        /// The last answer a scene gave, the controller being out of a window now.
        case lastScene
        /// `UIScreen.main`, the pre-#982 input: only before any scene was read.
        case screen
    }

    public let isLandscape: Bool
    public let source: Source

    public init(isLandscape: Bool, source: Source) {
        self.isLandscape = isLandscape
        self.source = source
    }

    /// - Parameters:
    ///   - sceneIsLandscape: the keyboard window scene's interface orientation, or nil
    ///     when there is no scene yet or its orientation is unknown.
    ///   - lastSceneIsLandscape: the last non-nil `sceneIsLandscape` seen, or nil when
    ///     no scene has been read yet. `KeyboardOrientationMemory` keeps it.
    ///   - screenSize: `UIScreen.main.bounds.size`.
    public static func resolve(
        sceneIsLandscape: Bool?,
        lastSceneIsLandscape: Bool? = nil,
        screenSize: CGSize
    ) -> KeyboardOrientation {
        if let sceneIsLandscape {
            return KeyboardOrientation(isLandscape: sceneIsLandscape, source: .scene)
        }
        if let lastSceneIsLandscape {
            return KeyboardOrientation(isLandscape: lastSceneIsLandscape, source: .lastScene)
        }
        // Same comparison as the vendored `UIScreen.isDeviceLandscape` it replaces.
        return KeyboardOrientation(isLandscape: screenSize.width > screenSize.height, source: .screen)
    }
}

/// Remembers the last orientation a scene gave, and resolves with it (#982).
///
/// A value type so the rule is tested here without UIKit; the keyboard holds one
/// instance for the whole extension process, in `KeyboardSceneOrientation`.
public struct KeyboardOrientationMemory: Equatable, Sendable {
    public private(set) var lastSceneIsLandscape: Bool?

    public init() {}

    /// Resolves, and records `sceneIsLandscape` first when there is one.
    public mutating func resolve(sceneIsLandscape: Bool?, screenSize: CGSize) -> KeyboardOrientation {
        if let sceneIsLandscape {
            lastSceneIsLandscape = sceneIsLandscape
        }
        return KeyboardOrientation.resolve(
            sceneIsLandscape: sceneIsLandscape,
            lastSceneIsLandscape: lastSceneIsLandscape,
            screenSize: screenSize
        )
    }
}
