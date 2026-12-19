// DictusKeyboard/Vendored/Models/DeviceContext.swift
// Vendored from giellakbd-ios Keyboard/Models/DeviceContext.swift
// Dependencies: DeviceKit (SPM)

import DeviceKit
import DictusCore
import UIKit

/// Centralized source of truth for device type, size, and orientation detection
/// Wraps DeviceKit's Device to provide additional computed properties
struct DeviceContext {
    let device: Device
    let isLandscape: Bool
    /// Hardware iPad guard (`DeviceCapabilities.isIPad`), cached once per extension process
    /// (#1310, K3). Catches iPads unknown to DeviceKit (e.g. iPad mini A20 Pro, `iPad19,2`)
    /// and stays true in both native and compatibility hosts.
    let isHardwareIPad: Bool
    /// Screen size used to classify iPads via `PadKeyboardSize.forScreen` (#1310).
    /// Nil on iPhone so the iPhone path never touches `KeyboardSceneOrientation.screenSize`.
    let padScreenSize: CGSize?

    private static let cachedIsHardwareIPad = DeviceCapabilities.current().isIPad

    init(
        device: Device,
        isLandscape: Bool,
        isHardwareIPad: Bool = Self.cachedIsHardwareIPad,
        padScreenSize: CGSize? = nil
    ) {
        self.device = device
        self.isLandscape = isLandscape
        self.isHardwareIPad = isHardwareIPad
        self.padScreenSize = padScreenSize
    }

    // MARK: - Device Property Accessors

    var isPad: Bool { device.isPad || isHardwareIPad }
    var isPhone: Bool { !isHardwareIPad && device.isPhone }
    var hasSensorHousing: Bool { device.hasSensorHousing }
    /// The iPhone Duo (`iPhone19,4`), and its simulator. DeviceKit 5.10.0 (#1156).
    var isFoldable: Bool { device.isFoldable }

    var screenInches: CGFloat {
        let maxSupportedInches = 13.0
        return device.diagonal > 0
            ? device.diagonal
            : maxSupportedInches
    }

    // MARK: - iPad Size Categories

    /// iPad size class from the screen's shorter side (`PadKeyboardSize`: mini < 800,
    /// 11" < 1000, 13" otherwise) instead of DeviceKit's diagonal (#1310, K3). Nil on iPhone.
    var padSize: PadKeyboardSize? {
        guard isPad else { return nil }
        let screen = padScreenSize ?? KeyboardSceneOrientation.screenSize
        guard screen.width > 0, screen.height > 0 else { return nil }
        return PadKeyboardSize.forScreen(screen)
    }

    var isMiniIPad: Bool {
        padSize == .mini
    }

    var isMediumIPad: Bool {
        padSize == .elevenInch
    }

    var isLargeIPad: Bool {
        padSize == .thirteenInch
    }

    // MARK: - Orientation-Specific iPad Categories

    var isLargeLandscape: Bool {
        isLargeIPad && isLandscape
    }

    var isSmallOrMediumLandscape: Bool {
        (isMiniIPad || isMediumIPad) && isLandscape
    }

    // MARK: - Trait Collection Helpers

    func shouldUseIPadLayout(traitCollection: UITraitCollection) -> Bool {
        isPad && traitCollection.userInterfaceIdiom == .pad
    }

    func isIPhoneAppRunningOnIPad(traitCollection: UITraitCollection) -> Bool {
        isPad && traitCollection.userInterfaceIdiom == .phone
    }

    // MARK: - Factory

    /// Orientation comes from the keyboard's own window scene since #982, through
    /// `KeyboardSceneOrientation`; it used to be `UIScreen.main.isDeviceLandscape`.
    static var current: DeviceContext {
        let isHardwareIPad = Self.cachedIsHardwareIPad
        return DeviceContext(
            device: Device.current,
            isLandscape: KeyboardSceneOrientation.current.isLandscape,
            isHardwareIPad: isHardwareIPad,
            padScreenSize: isHardwareIPad ? KeyboardSceneOrientation.screenSize : nil
        )
    }
}

// MARK: - Orientation from the keyboard's window scene (#982)

/// Reads the orientation of the panel the keyboard is actually drawn on.
///
/// WHY not `UIScreen.main`: on the iPhone Duo it is the cover panel's screen even when
/// the keyboard is on the inner panel (#785, #982), so inner landscape read as portrait.
/// A `UIWindowScene` belongs to one display, and its interface orientation is the one
/// the host app is laid out in, which is the one the keyboard must follow.
///
/// WHY a controller and not a scene is remembered: the scene is looked up from the
/// controller's view on every read, so it is never an old presentation's scene. iOS
/// caches input view controllers (#128), and the last one to appear is the one on
/// screen, so `viewWillAppear` hands itself over. When that view is not in a window
/// (a controller still in `viewDidLoad`, or the re-presentation that follows a rotation)
/// there is no scene to read, and the last orientation a scene gave answers instead;
/// `UIScreen.main`, what was read before #982, only answers before any scene was read.
/// The order is `KeyboardOrientationMemory`'s, tested in DictusCore.
///
/// `weak`, so tracking a controller never keeps a cached one alive (#128).
enum KeyboardSceneOrientation {
    private static weak var controller: UIInputViewController?

    /// One per extension process: a re-presentation may be another cached controller,
    /// and the orientation it needs is the one the previous controller's scene gave.
    private static var memory = KeyboardOrientationMemory()

    /// Called from `viewWillAppear`: the controller about to be on screen.
    static func track(_ controller: UIInputViewController) {
        self.controller = controller
    }

    /// The keyboard window scene, if the tracked controller is in a window. Both the
    /// view and the input view are tried, for the reason given on `isOnScreen`.
    static var scene: UIWindowScene? {
        controller?.viewIfLoaded?.window?.windowScene ?? controller?.inputView?.window?.windowScene
    }

    static var current: KeyboardOrientation {
        let interface = scene?.effectiveGeometry.interfaceOrientation ?? .unknown
        return memory.resolve(
            sceneIsLandscape: interface == .unknown ? nil : interface.isLandscape,
            screenSize: UIScreen.main.bounds.size
        )
    }

    /// The screen the keyboard is on, for the iPhone Duo's grid heights (#1158) and iPad's
    /// screen-based size class (#1310): the window scene's, else the last one a scene gave,
    /// else `UIScreen.main` (before any scene was seen, the first `viewDidLoad` of the
    /// process). The order is `KeyboardScreenMemory`'s, tested in DictusCore.
    ///
    /// On an ordinary iPhone this is never read unless a Duo switch is enabled.
    static var screenSize: CGSize { screenSize(seen: nil) }

    /// The same memory, given the screen of the window a caller is in when it has one: the
    /// key grid's own window, which the plane read before (#1157). Both paths share this one
    /// memory, so a plane computed outside a window (the re-presentation after a rotation,
    /// `viewWillAppear` → `updateTheme`) picks the posture the height was chosen for, not the
    /// cover `UIScreen.main` reports on the open panel (CodeRabbit on #1162).
    static func screenSize(seen: CGSize?) -> CGSize {
        screenMemory.resolve(sceneScreen: seen ?? scene?.screen.bounds.size, mainScreen: UIScreen.main.bounds.size)
    }

    /// One per extension process, like `memory`, for the same reason.
    private static var screenMemory = KeyboardScreenMemory()

    /// For the `computeKbHeight` log: the source, the scene's raw orientation
    /// (0 = none or unknown, 1 portrait, 3 / 4 landscape) and the scene's screen, which
    /// on the Duo is the panel `UIScreen.main` is not.
    static var probeDetails: String {
        let orientation = current
        let interface = scene?.effectiveGeometry.interfaceOrientation ?? .unknown
        let sceneScreen = scene.map { "\(Int($0.screen.bounds.width))x\(Int($0.screen.bounds.height))" } ?? "none"
        return "orientSource=\(orientation.source.rawValue) sceneOrient=\(interface.rawValue) sceneScreen=\(sceneScreen)"
    }
}
