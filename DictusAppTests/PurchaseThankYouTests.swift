// DictusAppTests/PurchaseThankYouTests.swift
import XCTest
@testable import DictusApp

/// Two paywalls on screen observe the same purchase (#1351): the iPad's Dictus Pro page
/// under the end-of-trial sheet, the trial hub under its offers.
final class PurchaseThankYouTests: XCTestCase {
    func testOnlyThePaywallThatStartedThePurchaseThanks() {
        var page = PurchaseThankYou()
        var sheet = PurchaseThankYou()

        sheet.operationStarted()
        for state in [PurchaseState.purchasing, .success] {
            page.stateChanged(to: state)
            sheet.stateChanged(to: state)
        }

        XCTAssertTrue(sheet.isShown)
        XCTAssertFalse(page.isShown)
    }

    func testThePageThanksForItsOwnPurchase() {
        var page = PurchaseThankYou()
        page.operationStarted()
        page.stateChanged(to: .purchasing)
        page.stateChanged(to: .success)
        XCTAssertTrue(page.isShown)

        page.close()
        XCTAssertFalse(page.isShown)
    }

    func testACancelledPurchaseLeavesTheNextOneToWhoStartsIt() {
        for ending in [PurchaseState.idle, .pending, .failed("")] {
            var page = PurchaseThankYou()
            page.operationStarted()
            page.stateChanged(to: .purchasing)
            page.stateChanged(to: ending)

            // The sheet's purchase, seen from the page.
            page.stateChanged(to: .purchasing)
            page.stateChanged(to: .success)
            XCTAssertFalse(page.isShown, "\(ending)")
        }
    }
}
