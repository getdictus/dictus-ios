// DictusCore/Tests/DictusCoreTests/Polish/SmartModeAccessibilityActionsTests.swift
// The mic pill's VoiceOver actions follow the fan (#397).
import XCTest
@testable import DictusCore

final class SmartModeAccessibilityActionsTests: XCTestCase {

    private let list = SmartModeCatalogue.notes
    private let structured = SmartModeCatalogue.structured
    private let german = SmartModeCatalogue.translate(to: .german)

    private func actions(pinned: [SmartMode],
                         armed: SmartMode? = nil,
                         reason: SmartModeUnavailableReason? = nil,
                         paywallVisible: Bool = true) -> [SmartModeFanEntry] {
        SmartModeAccessibilityActions.entries(
            pinned: pinned, armed: armed, reason: reason, paywallVisible: paywallVisible
        )
    }

    // MARK: - One action per pinned mode, in the pinned order

    func testOneArmingActionPerPinnedModeInThePinnedOrder() {
        XCTAssertEqual(
            actions(pinned: [german, list, structured]).map(\.id),
            [german.id, list.id, structured.id]
        )
        // Reordering the pinned list reorders the actions: they are the user's order,
        // not the catalogue's.
        XCTAssertEqual(
            actions(pinned: [structured, german, list]).map(\.id),
            [structured.id, german.id, list.id]
        )
    }

    /// The fan draws three modes at most, and the rotor offers exactly what the fan
    /// draws: a fourth pinned identifier the fan cannot show is not an action either.
    func testNoMoreArmingActionsThanTheFanHasRows() {
        let pinned = [german, list, structured, SmartModeCatalogue.message]
        let modes = actions(pinned: pinned).filter { $0.smartMode != nil }
        XCTAssertEqual(modes.count, SmartModeCatalogue.maximumPinnedModes)
        XCTAssertEqual(modes.map(\.id), pinned.prefix(SmartModeCatalogue.maximumPinnedModes).map(\.id))
    }

    // MARK: - Disarm only when something is armed

    func testDisarmIsAbsentWhenNothingIsArmed() {
        XCTAssertFalse(actions(pinned: [list, german]).contains(.normal))
    }

    func testDisarmIsOfferedLastWhenAModeIsArmed() {
        let result = actions(pinned: [list, german], armed: german)
        XCTAssertEqual(result.map(\.id), [list.id, german.id, SmartModeFanEntry.normal.id])
    }

    /// #402's case: nothing pinned, a mode still armed. The fan opens on Normal alone
    /// because that row is the only way out, and the rotor keeps the same way out.
    func testDisarmSurvivesAnEmptyPinnedListWhileAModeIsArmed() {
        XCTAssertEqual(actions(pinned: [], armed: german), [.normal])
    }

    /// And with nothing pinned and nothing armed the fan refuses to open, so the rotor
    /// has nothing to offer.
    func testNothingPinnedAndNothingArmedOffersNoAction() {
        XCTAssertTrue(actions(pinned: []).isEmpty)
    }

    // MARK: - Same rows as the gesture

    /// What makes "an action arms the same mode as the gesture" true by construction:
    /// every action IS a fan row, the value a release on that row commits, and the
    /// drag's own hit test lands on it.
    func testEveryActionIsTheRowTheDragWouldSelect() {
        let pinned = [german, list, structured]
        let armed = list
        let fan = SmartModeFanLayout.entries(pinned: pinned, armed: armed)
        let height: CGFloat = 205
        for action in actions(pinned: pinned, armed: armed) {
            guard let index = fan.firstIndex(of: action) else {
                return XCTFail("\(action.id) is not a fan row")
            }
            let rowHeight = SmartModeFanLayout.rowHeight(
                availableHeight: height, entryCount: fan.count, showsReason: false
            )
            let selected = SmartModeFanLayout.entryIndex(
                atY: (CGFloat(index) + 0.5) * rowHeight,
                availableHeight: height,
                entryCount: fan.count,
                showsReason: false
            )
            XCTAssertEqual(selected.map { fan[$0] }, action, "the drag and the action disagree on \(action.id)")
        }
    }

    func testAnArmingActionCarriesTheModeItArms() {
        for action in actions(pinned: [german, list]) {
            guard case .mode(let mode) = action else { return XCTFail("\(action.id) is not a mode") }
            XCTAssertEqual(action.smartMode, mode)
        }
    }

    // MARK: - The gate

    /// The non-subscriber's fan shows the default pins greyed beside a Dictus Pro row.
    /// The rotor offers the same mode rows — invoking one is refused like a release on
    /// a greyed row — and never the Pro row, which leaves for the paywall.
    func testTheNonSubscribersActionsAreTheFansModeRowsWithoutTheProRow() {
        let result = actions(pinned: [german], reason: .notSubscribed, paywallVisible: true)
        let fanModes = SmartModeFanLayout.entries(pinned: [german], armed: nil, offersProUpgrade: true)
            .filter { $0.smartMode != nil }
        XCTAssertEqual(result, fanModes)
        XCTAssertFalse(result.contains(.pro))
    }

    /// Nothing on sale and nothing paid: the long press opens nothing (#460), and the
    /// rotor offers nothing either — not even Disarm, exactly as the fan would not.
    func testAHiddenSurfaceOffersNoAction() {
        XCTAssertTrue(
            actions(pinned: [list], armed: list, reason: .notSubscribed, paywallVisible: false).isEmpty
        )
    }

    /// A device reason greys the modes but keeps the fan, so it keeps the actions.
    func testADeviceReasonKeepsTheActions() {
        XCTAssertEqual(
            actions(pinned: [list], armed: list, reason: .appleIntelligenceNotEnabled).map(\.id),
            [list.id, SmartModeFanEntry.normal.id]
        )
    }
}
