// DictusAppTests/SubscriptionRefundRevocationTests.swift
// A refund granted by Apple revokes the purchase, and Pro ends with no scan asked (#1224).
import XCTest
import Combine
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
///
/// WHY the test reads StoreKit while it waits (#1283): on the iOS 26.2 CI simulator the
/// revocation is usually delivered within a second, but now and then it seems held back
/// until something in the process reads StoreKit. In every red run that timed it, the
/// delivery came 0.2 to 0.8 s after the first read that followed the refund, the one made
/// for the failure message, whether that read came after 10 s (run 49144073744) or after
/// 30 s (runs 49865238255 and 49866859564): a longer wait only moved it. The reads never
/// touch the manager, so Pro can still only end through its listeners.
@MainActor
final class SubscriptionRefundRevocationTests: XCTestCase {
    /// Guards against a hang, for a whole test; no pass depends on it. Below the 120 s
    /// allowance CI gives each test, so a hang ends on this file's message and not on a
    /// killed runner.
    private static let hangLimit: TimeInterval = 90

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
        let hangDeadline = Date().addingTimeInterval(Self.hangLimit)
        // Trials off: one already running on this simulator would keep Pro on after the
        // refund. Only read differently, never cleared; the App Group stays the real one.
        var environment = ProTrialEnvironment.live
        environment.paywallVisible = false
        let proStatus = ProStatusManager(environment: environment)
        let manager = SubscriptionManager(proStatus: proStatus, listensForUpdates: true)
        await manager.launchScan?.value
        XCTAssertFalse(proStatus.isPaid, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "nothing bought, no refund button", file: file, line: line)

        // Bought. The scan is asked for here so the purchase half does not depend on
        // the listener; the refund half below does.
        let transaction = try await session.buyProduct(identifier: productID)
        try await Self.waitUntil("StoreKit lists \(productID)", before: hangDeadline) {
            await Self.storeKitOwns(productID)
        }
        // Waited for rather than asserted at once: the listener's own scan of the
        // purchase may start after this one, and then only the later scan publishes
        // (`ProScanGeneration`).
        await manager.refreshEntitlements()
        try await Self.waitUntil("Pro on and the refund offered after buying \(productID)",
                                 before: hangDeadline) {
            proStatus.isPaid && manager.refundableTransactionID == transaction.id
        }

        // Watches what StoreKit delivers, beside the manager's own listener, so a failure
        // says whether the revocation never arrived or arrived and was not acted on.
        let refundedAt = Date()
        let delivered = RevocationDelivery(transactionID: transaction.id, since: refundedAt)
        let watcher = Task { await delivered.watch() }
        defer { watcher.cancel() }
        // Every scan that publishes assigns `refundableTransactionID`, equal or not, so
        // this lists the manager's published scans after the refund: whether one ran,
        // and whether it still read the purchase as owned.
        var scans: [String] = []
        let scanWatch = manager.$refundableTransactionID.dropFirst().sink { id in
            scans.append(String(format: "%.1fs:%@", Date().timeIntervalSince(refundedAt),
                                id.map(String.init) ?? "nil"))
        }
        defer { scanWatch.cancel() }

        // The signal the test waits for: the manager turning Pro off.
        let proEnded = expectation(description: "Pro off after the refund of \(productID)")
        let proWatch = proStatus.$isPaid.filter { !$0 }.first().sink { _ in proEnded.fulfill() }
        defer { proWatch.cancel() }

        // Apple grants the refund: the transaction is revoked.
        try session.refundTransaction(identifier: UInt(transaction.id))

        // No scan asked from here on. The reads release a delivery StoreKit holds back
        // (see the type's comment); they start after a second, so a delivery that comes
        // on its own is still seen as such in the report.
        var reads = 0
        let reader = Task {
            while true {
                try await Task.sleep(for: .seconds(1))
                reads += 1
                _ = await Self.storeKitView(productID: productID)
            }
        }
        defer { reader.cancel() }
        let outcome = await XCTWaiter().fulfillment(of: [proEnded],
                                                    timeout: max(1, hangDeadline.timeIntervalSinceNow))
        let waited = Date().timeIntervalSince(refundedAt)
        let report = { "delivered \(delivered.summary), StoreKit reads: \(reads); published scans after the refund: "
            + "\(scans.isEmpty ? "none" : scans.joined(separator: ", "))" }
        if outcome != .completed {
            let storeKitNow = await Self.storeKitView(productID: productID)
            XCTFail(String(format: "Pro still on %.0f s after the refund of %@. ", waited, productID)
                    + "\(storeKitNow). \(report())", file: file, line: line)
        } else {
            print(String(format: "REFUND-TIMING %@: Pro off %.1f s after the refund; ", productID, waited)
                  + report())
        }
        XCTAssertFalse(proStatus.isProActive, "no trial in this test, so nothing else grants Pro",
                       file: file, line: line)
        XCTAssertEqual(manager.ownership, ProOwnership.none, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "a revoked purchase offers no refund",
                     file: file, line: line)
        XCTAssertFalse(AppGroup.defaults.bool(forKey: SharedKeys.proActive),
                       "the keyboard would still read Pro", file: file, line: line)
    }

    /// What StoreKit answers about `productID` right now. Reads only: nothing here reaches
    /// the manager.
    private static func storeKitView(productID: String) async -> String {
        var latest = "none"
        if case .verified(let transaction)? = await Transaction.latest(for: productID) {
            latest = "id=\(transaction.id) revoked=\(transaction.revocationDate != nil)"
        }
        var listed: [String] = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                listed.append("\(transaction.productID) id=\(transaction.id) revoked=\(transaction.revocationDate != nil)")
            }
        }
        return "Transaction.latest: \(latest); currentEntitlements: \(listed.isEmpty ? "none" : listed.joined(separator: ", "))"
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

    /// Polls `condition` every 100 ms, and ends the test if it still fails at `deadline`.
    private static func waitUntil(_ what: String, before deadline: Date,
                                  _ condition: () async -> Bool) async throws {
        while await !condition() {
            guard Date() < deadline else { throw TimedOut(what: what) }
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    private struct TimedOut: Error {
        let what: String
    }
}

/// Whether `Transaction.updates` delivered the revocation of one transaction.
@MainActor
private final class RevocationDelivery {
    let transactionID: UInt64
    let since: Date
    private(set) var seenAfter: TimeInterval?

    init(transactionID: UInt64, since: Date) {
        self.transactionID = transactionID
        self.since = since
    }

    var summary: String {
        seenAfter.map { String(format: "after %.1f s", $0) } ?? "never"
    }

    func watch() async {
        for await result in Transaction.updates {
            if case .verified(let transaction) = result, transaction.id == transactionID,
               transaction.revocationDate != nil, seenAfter == nil {
                seenAfter = Date().timeIntervalSince(since)
            }
        }
    }
}
