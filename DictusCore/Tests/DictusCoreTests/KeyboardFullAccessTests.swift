import XCTest
@testable import DictusCore

/// #1301: the toolbar read Full Access through one shared weak reference that every
/// keyboard instance overwrote as it appeared, so an instance could show another one's
/// value, or the « Allow Full Access » banner once the last writer was released.
///
/// `showsBanner` is what `ToolbarView` receives as `showsFullAccessBanner`, unchanged: the
/// assertions on it are assertions on the toolbar's decision.
final class KeyboardFullAccessTests: XCTestCase {

    /// Stands in for `KeyboardViewController`: it owns its `KeyboardFullAccess`, built from
    /// its own `hasFullAccess`, and refreshes it as it appears, as the controller does in
    /// `viewWillAppear`.
    private final class Instance {
        let fullAccess: KeyboardFullAccess
        var hasFullAccess: Bool

        init(id: String, hasFullAccess: Bool) {
            self.hasFullAccess = hasFullAccess
            fullAccess = KeyboardFullAccess(controllerID: id, isGranted: hasFullAccess)
        }

        func willAppear() {
            fullAccess.refresh(hasFullAccess)
        }
    }

    /// Two instances overlap: iOS brings the cached one back for a moment, after the new
    /// one appeared, then releases it (#134). The one left on screen keeps its own value.
    func testRemainingInstanceKeepsItsOwnFullAccessWhenTheOtherIsReleased() {
        var stale: Instance? = Instance(id: "stale", hasFullAccess: true)
        let visible = Instance(id: "visible", hasFullAccess: true)
        stale?.willAppear()
        visible.willAppear()
        stale?.willAppear()

        weak var releasedAccess = stale?.fullAccess
        stale = nil
        XCTAssertNil(releasedAccess, "the released instance must really be gone")

        XCTAssertTrue(visible.fullAccess.isGranted)
        XCTAssertFalse(visible.fullAccess.showsBanner, "Full Access is on: no banner")
    }

    /// The banner still shows on an instance without Full Access, whatever another
    /// instance last saw.
    func testBannerShowsOnTheInstanceWithoutFullAccess() {
        let granted = Instance(id: "granted", hasFullAccess: true)
        let refused = Instance(id: "refused", hasFullAccess: false)
        refused.willAppear()
        granted.willAppear()

        XCTAssertTrue(refused.fullAccess.showsBanner)
        XCTAssertFalse(granted.fullAccess.showsBanner)
    }

    /// A value read too early is corrected by the next appearance.
    func testRefreshFollowsTheOwningController() {
        let instance = Instance(id: "only", hasFullAccess: false)
        XCTAssertTrue(instance.fullAccess.showsBanner)

        instance.hasFullAccess = true
        instance.willAppear()
        XCTAssertFalse(instance.fullAccess.showsBanner)
    }
}
