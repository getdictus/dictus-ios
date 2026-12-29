// DictusCore/Sources/DictusCore/KeyboardFullAccess.swift
import Combine

/// Full Access as one keyboard instance sees it (#1301).
///
/// WHY one per controller, and not a read through `KeyboardState.controller`: iOS keeps
/// several `KeyboardViewController` instances alive at once (#128, #134). The shared
/// reference is a single `weak var` that each instance overwrites as it appears, so a view
/// reading through it got another instance's value, or nil once that instance was
/// released, and `?? false` then showed the « Allow Full Access » banner while Full Access
/// was on. The controller that owns a view creates this from its own `hasFullAccess` and
/// refreshes it as it appears; the view reads nothing else.
///
/// Same shape as Hex's keyboard, where each `KeyboardViewController` owns its view model
/// and pushes its own `hasFullAccess` into it (anomalyco/hex, branch dev,
/// `ios/HEXKeyboard/KeyboardViewController.swift`: `let viewModel = KeyboardViewModel()`,
/// `viewModel.applyBridgeState(hasFullAccess: …)`).
///
/// WHY an `ObservableObject`: the controller refreshes the value after its SwiftUI view
/// exists, and the view has to redraw when it changes. The view holds it, the controller
/// owns it, and it points back at neither, so it adds no retain cycle (#134).
public final class KeyboardFullAccess: ObservableObject {
    /// The controller this value belongs to, for the log.
    public let controllerID: String

    /// The owning controller's `hasFullAccess`, as of its last refresh.
    @Published public private(set) var isGranted: Bool

    public init(controllerID: String, isGranted: Bool) {
        self.controllerID = controllerID
        self.isGranted = isGranted
    }

    /// Called by the owning controller, with its own `hasFullAccess`, each time it appears.
    /// Writes only on a change, so an unchanged value does not redraw the toolbar.
    public func refresh(_ isGranted: Bool) {
        guard self.isGranted != isGranted else { return }
        self.isGranted = isGranted
    }

    /// Whether the toolbar shows the « Allow Full Access » banner in place of its controls.
    /// `ToolbarView` takes this value as is (`showsFullAccessBanner`), so the tests of this
    /// type test the toolbar's own decision.
    public var showsBanner: Bool { !isGranted }
}
