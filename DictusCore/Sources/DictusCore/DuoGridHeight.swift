// DictusCore/Sources/DictusCore/DuoGridHeight.swift
// The key grid's height on the iPhone Duo, per posture (#1158).
import CoreGraphics

/// The key grid's four-row height on the iPhone Duo, per posture (#1158), behind the Debug
/// switch « Hauteurs iPhone Duo » (`KeyboardFeatureSettings.isDuoGridHeightsEffective`).
///
/// The grid is the view under the 52 pt toolbar, and `KeyboardHeightProvider` declares its
/// height plus the toolbar's as the keyboard's height (#166). Today the Duo gets the 5.4-inch
/// iPhone's heights, 216 pt upright and 170 pt turned, and Apple's rows (#1157,
/// `KeyPlaneGeometry.appleDuo`) need more on the open panel: 39 pt keys on a 51.7 pt pitch
/// upright, 46 pt on 59.7 pt turned. Where the grid is too short, the key plane falls back to
/// its even grid, so the open panel never got Apple's rows.
///
/// The height is what Apple's four rows need (`KeyPlaneGeometry.requiredHeight`: keycaps,
/// the gaps between them, the inset under the last row), rounded up to a whole point so the
/// declared height stays on whole points:
///
/// | Posture | Rows need | Grid | Today |
/// | --- | --- | --- | --- |
/// | Cover | 216 | 216 | 216 |
/// | Open, upright | 198.1 | 199 | 170 |
/// | Open, turned | 228.1 | 229 | 216 |
///
/// WHY the rows and not Apple's keyboard frame (304, 264 and 350 pt, #785 study): iOS adds
/// a band of its own under a third-party keyboard (37, 23 and 75 pt measured with today's
/// heights), and Dictus's toolbar is 52 pt; Apple's frame less those leaves 215, 189 and
/// 223 pt for the grid, which is too short for Apple's rows on both open postures. The rows
/// are what the hand meets, so they win, and the frame ends a few points above Apple's.
///
/// The number row (#331) keeps its rule: the provider grows a four-row height by a fifth
/// row of the same height, so a Duo with the row on gets 270 pt on the cover (as today) and
/// 286.25 pt open and turned, with even rows (the key plane is for four rows only). Upright
/// on the open panel is a landscape interface, which draws no number row.
///
/// Hex (anomalyco/hex, branch `dev` at `f1e4d663`, MIT, Copyright (c) 2026 Christopher
/// Langton) sizes its keyboard the same way: a height per posture from its own rows
/// (`ios/HEXShared/FullKeyboard/KeyboardLayout.swift:769-777`, `height(for:posture:…)`),
/// asked for again when the posture read from the window's screen changes
/// (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:423-442`, `syncPosture()`). The
/// idea is credited; no Hex code is copied.
public enum DuoGridHeight {

    /// The posture whose grid height replaces today's, or nil to keep today's height: not a
    /// foldable iPhone, the switch off, or the folded device turned (678×466, whose rows were
    /// not measured and which keeps the iPhone plane, `KeyPlaneDuoPosture.forScreen`).
    ///
    /// `enabled` and `screen` are autoclosures, read in that order and only on a foldable
    /// iPhone: every other iPhone reads neither the switch nor the screen, so its height is
    /// computed from exactly what it was computed from before #1158.
    public static func posture(
        isFoldable: Bool,
        enabled: @autoclosure () -> Bool,
        screen: @autoclosure () -> CGSize
    ) -> KeyPlaneDuoPosture? {
        guard isFoldable, enabled() else { return nil }
        return KeyPlaneDuoPosture.forScreen(screen())
    }

    /// The four-row grid height for a posture: Apple's rows, rounded up to a whole point.
    public static func gridHeight(for posture: KeyPlaneDuoPosture) -> CGFloat {
        KeyPlaneGeometry.appleDuo(posture).requiredHeight.rounded(.up)
    }

    /// The four-row height the provider starts from: the posture's, or `today` (the height
    /// the provider would give without #1158) when there is no posture.
    public static func baseHeight(today: CGFloat, posture: KeyPlaneDuoPosture?) -> CGFloat {
        guard let posture else { return today }
        return gridHeight(for: posture)
    }
}

/// Remembers the last screen the keyboard's window scene was on (#1158), the way
/// `KeyboardOrientationMemory` remembers its orientation (#982).
///
/// WHY: the posture is read from the scene's screen, and a controller is not always in a
/// window when its height is computed (the re-presentation after a rotation runs
/// `viewWillAppear` outside one). `UIScreen.main` is the cover on the Duo even on the inner
/// panel, so it is the answer only before any scene was seen.
public struct KeyboardScreenMemory: Equatable, Sendable {
    public private(set) var lastSceneScreen: CGSize?

    public init() {}

    /// The scene's screen when there is one (and records it), else the last one a scene
    /// gave, else `mainScreen`, read only then.
    public mutating func resolve(sceneScreen: CGSize?, mainScreen: @autoclosure () -> CGSize) -> CGSize {
        if let sceneScreen, sceneScreen.width > 0, sceneScreen.height > 0 {
            lastSceneScreen = sceneScreen
            return sceneScreen
        }
        return lastSceneScreen ?? mainScreen()
    }
}
