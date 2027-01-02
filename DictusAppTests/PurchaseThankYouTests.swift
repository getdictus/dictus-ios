// DictusAppTests/PurchaseThankYouTests.swift
import XCTest
import Combine
import DictusCore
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

    @MainActor
    func testAStartDuringAnOperationIsRefusedAndTheThankYouStays() async {
        let manager = Self.idleManager()
        var paywall = PurchaseThankYou()
        let watch = manager.$purchaseState.dropFirst().sink { paywall.stateChanged(to: $0) }
        defer { watch.cancel() }

        let (payment, sheet) = AsyncStream<Void>.makeStream()
        let isFirstStarted = manager.start {
            for await _ in payment {}
            return .success
        }
        if isFirstStarted { paywall.operationStarted() }
        XCTAssertTrue(isFirstStarted)

        // Same turn of the main actor: the first operation's task has not run yet.
        XCTAssertFalse(manager.start { .failed("") })
        // Lets a second operation started by mistake end before the first.
        for _ in 0..<100 { await Task.yield() }
        XCTAssertEqual(manager.purchaseState, .purchasing)
        XCTAssertFalse(manager.start { .failed("") })

        sheet.finish()
        await Self.waitForTheEnd(of: manager)
        XCTAssertEqual(manager.purchaseState, .success)
        XCTAssertTrue(paywall.isShown)
    }

    @MainActor
    func testEveryEndingAllowsTheNextStart() async {
        let manager = Self.idleManager()
        for ending in [PurchaseState.idle, .pending, .failed(""), .success] {
            XCTAssertTrue(manager.start { ending }, "before \(ending)")
            await Self.waitForTheEnd(of: manager)
            XCTAssertEqual(manager.purchaseState, ending)
        }
        XCTAssertTrue(manager.start { .idle })
        await Self.waitForTheEnd(of: manager)
    }

    /// A manager that never calls StoreKit.
    @MainActor
    private static func idleManager() -> SubscriptionManager {
        SubscriptionManager(proStatus: ProStatusManager(), listensForUpdates: false, scansAtLaunch: false)
    }

    @MainActor
    private static func waitForTheEnd(of manager: SubscriptionManager) async {
        let deadline = Date().addingTimeInterval(5)
        while manager.purchaseState == .purchasing, Date() < deadline { await Task.yield() }
    }
}
