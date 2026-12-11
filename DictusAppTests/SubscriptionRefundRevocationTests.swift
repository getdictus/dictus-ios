// DictusAppTests/SubscriptionRefundRevocationTests.swift
// A refund granted by Apple revokes the purchase, and Pro ends with no scan asked (#1224).
import XCTest
import StoreKitTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: see `SubscriptionForegroundRefreshTests`. `SKTestSession`
/// needs a process StoreKit treats as an app.
///
/// WHY the manager listens here, unlike the #900 test: the listeners are what is under
/// test. After the purchase is confirmed, nothing in the test asks for a scan; only
/// `Transaction.updates` (and, for a subscription, the group's status updates) can
/// turn Pro off. The host app's own manager does not listen under the unit-test host
/// (`DictusApp.isUnitTestHost`), so it cannot do it in their place, and the test's
/// `ProStatusManager` only changes when the test's manager writes.
///
/// The lifetime case isolates `Transaction.updates`: a non-consumable has no
/// subscription status, so `Product.SubscriptionInfo.Status.updates` never fires for it.
@MainActor
final class SubscriptionRefundRevocationTests: XCTestCase {
    private var session: SKTestSession?

    override func setUp() async throws {
        let session = try SKTestSession(configurationFileNamed: "StoreKitConfig")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        self.session = session
        AppGroup.defaults.set(false, forKey: SharedKeys.proActive)
    }

    override func tearDown() async throws {
        session?.clearTransactions()
        session = nil
        AppGroup.defaults.set(false, forKey: SharedKeys.proActive)
    }

    func testRefundedLifetimeEndsProThroughTransactionUpdates() async throws {
        try await assertRefundEndsPro(productID: ProProductID.lifetime)
    }

    func testRefundedYearlySubscriptionEndsProThroughTheListeners() async throws {
        try await assertRefundEndsPro(productID: ProProductID.yearly)
    }

    private func assertRefundEndsPro(productID: String,
                                     file: StaticString = #filePath,
                                     line: UInt = #line) async throws {
        let session = try XCTUnwrap(session)
        let proStatus = ProStatusManager()
        let manager = SubscriptionManager(proStatus: proStatus, listensForUpdates: true)
        await manager.launchScan?.value
        XCTAssertFalse(proStatus.isPaid, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "nothing bought, no refund button", file: file, line: line)

        // Bought. The scan is asked for here so the purchase half does not depend on
        // the listener; the refund half below does.
        let transaction = try await session.buyProduct(identifier: productID)
        try await Self.waitUntil("StoreKit lists \(productID)") {
            await Self.storeKitOwns(productID)
        }
        // Waited for rather than asserted at once: the listener's own scan of the
        // purchase may start after this one, and then only the later scan publishes
        // (`ProScanGeneration`).
        await manager.refreshEntitlements()
        try await Self.waitUntil("Pro on and the refund offered after buying \(productID)") {
            proStatus.isPaid && manager.refundableTransactionID == transaction.id
        }

        // Apple grants the refund: the transaction is revoked.
        try session.refundTransaction(identifier: UInt(transaction.id))

        // No scan asked from here on.
        try await Self.waitUntil("Pro off after the refund of \(productID)") {
            !proStatus.isPaid
        }
        XCTAssertFalse(proStatus.isProActive, "no trial in this test, so nothing else grants Pro",
                       file: file, line: line)
        XCTAssertEqual(manager.ownership, ProOwnership.none, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "a revoked purchase offers no refund",
                     file: file, line: line)
        XCTAssertFalse(AppGroup.defaults.bool(forKey: SharedKeys.proActive),
                       "the keyboard would still read Pro", file: file, line: line)
    }

    private static func storeKitOwns(_ productID: String) async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == productID,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    /// Polls `condition` every 100 ms, failing after ten seconds.
    private static func waitUntil(_ what: String, _ condition: () async -> Bool) async throws {
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTFail("timed out: \(what)")
    }
}
