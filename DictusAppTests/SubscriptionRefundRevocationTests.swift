// DictusAppTests/SubscriptionRefundRevocationTests.swift
// A refund granted by Apple revokes the purchase, and Pro ends with no scan asked (#1224).
import XCTest
import Combine
import StoreKit
import StoreKitTest
@testable import DictusCore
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
/// delivery came 0.2 to 1.0 s after the first read that followed the refund, the one made
/// for the failure message, whether that read came after 10 s (run 49144073744) or after
/// 30 s (runs 49865238255, 49866859564 and 50018318365): a longer wait only moved it. The
/// reads never touch the manager, so Pro can still only end through its listeners.
///
/// WHY the test reads the app's log: what reaches the manager's listeners, and which of its
/// scans were superseded, is visible nowhere else. Each update is logged before the scan it
/// starts, so the log tells which update ended Pro.
@MainActor
final class SubscriptionRefundRevocationTests: XCTestCase {
    /// How long each condition of the purchase half may take.
    private static let purchaseBudget: TimeInterval = 10
    /// Watchdog for StoreKit testing to deliver an update to the manager. It only ends a
    /// hang: how long the simulator takes says nothing about the app.
    private static let deliveryWatchdog: TimeInterval = 50
    /// How long the app may take to end Pro once its listener has the revocation.
    private static let appBudget: TimeInterval = 30

    private var session: SKTestSession?

    override func setUp() async throws {
        let session = try SKTestSession(configurationFileNamed: "StoreKitConfig")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        self.session = session
        // Above the sum of the limits of one test, so a hang ends on this file's message.
        // CI caps it at the same 180 s.
        executionTimeAllowance = 180
        PersistentLog.fileURLOverrideForTesting = FileManager.default.temporaryDirectory
            .appendingPathComponent("SubscriptionRefundRevocationTests-\(UUID().uuidString).log")
        // Also forgets the last line written, which would collapse an equal first one here.
        PersistentLog.clear()
        AppGroup.defaults.set(false, forKey: SharedKeys.proActive)
    }

    override func tearDown() async throws {
        session?.clearTransactions()
        session = nil
        AppGroup.defaults.set(false, forKey: SharedKeys.proActive)
        PersistentLog.flush()
        if let url = PersistentLog.fileURLOverrideForTesting { try? FileManager.default.removeItem(at: url) }
        PersistentLog.fileURLOverrideForTesting = nil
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
        // Trials off: one already running on this simulator would keep Pro on after the
        // refund. Only read differently, never cleared; the App Group stays the real one.
        var environment = ProTrialEnvironment.live
        environment.paywallVisible = false
        let proStatus = ProStatusManager(environment: environment)
        let manager = SubscriptionManager(proStatus: proStatus, listensForUpdates: true)
        // Every scan that publishes assigns `refundableTransactionID`, equal or not, so
        // this lists the manager's published scans.
        var scans: [(at: Date, refundable: UInt64?)] = []
        let scanWatch = manager.$refundableTransactionID.dropFirst().sink { scans.append((Date(), $0)) }
        defer { scanWatch.cancel() }
        // Whether the manager ran at least `count` scans and none is still running. Counted
        // in scans and not in updates received: the listener of the previous test's manager
        // can still log an update here while it ends, and starts no scan for it.
        let scansAreOver = { (count: Int) -> Bool in
            let log = ManagerLog.read()
            return log.scans >= count && scans.count + log.supersededScans == log.scans
        }
        await manager.launchScan?.value
        XCTAssertFalse(proStatus.isPaid, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "nothing bought, no refund button", file: file, line: line)

        // Bought. The scan is asked for here so the purchase half does not depend on
        // the listener; the refund half below does.
        let transaction = try await session.buyProduct(identifier: productID)
        try await Self.waitUntil("StoreKit lists \(productID)", within: Self.purchaseBudget) {
            await Self.storeKitOwns(productID)
        }
        // Waited for rather than asserted at once: the listener's own scan of the
        // purchase may start after this one, and then only the later scan publishes
        // (`ProScanGeneration`).
        await manager.refreshEntitlements()
        try await Self.waitUntil("Pro on and the refund offered after buying \(productID)",
                                 within: Self.purchaseBudget) {
            proStatus.isPaid && manager.refundableTransactionID == transaction.id
        }

        let reader = StoreKitReader(productID: productID)
        defer { reader.stop() }
        // The purchase's own updates are let through first: one still on its way would
        // start a scan after the refund, and that scan could end Pro in the listener's place.
        try await Self.waitUntil("the listener receives the purchase of \(productID)",
                                 within: Self.deliveryWatchdog) {
            ManagerLog.read().receivedPurchase(of: transaction.id)
        }
        var updatesPerChange = 1
        if productID != ProProductID.lifetime {
            // The group's status comes with its transaction (every purchase measured on iOS
            // 27.2). Given time but not required, as no CI run says whether 26.2 always sends
            // it; one that came after the refund would show as Pro ending before the refund.
            let hasStatus = await Self.holds(within: Self.purchaseBudget) { ManagerLog.read().receivedStatus }
            updatesPerChange = hasStatus ? 2 : 1
        }
        // The launch's scan, the one asked for above, and one per update.
        let purchaseScans = 2 + updatesPerChange
        try await Self.waitUntil("the \(purchaseScans) scans of the purchase of \(productID) are over",
                                 within: Self.purchaseBudget) { scansAreOver(purchaseScans) }
        let purchaseLog = ManagerLog.read()

        // Watches what StoreKit delivers, beside the manager's own listener, so a failure
        // says whether the revocation never arrived or arrived and was not acted on.
        let refundedAt = Date()
        let delivered = RevocationDelivery(transactionID: transaction.id, since: refundedAt)
        let watcher = Task { await delivered.watch() }
        defer { watcher.cancel() }
        // The moment the manager turns Pro off, and whether its listener already had the
        // revocation then. Read inside the sink: nothing else runs on the main actor
        // between the two.
        var proOff: (at: Date, afterRevocation: Bool)?
        let proEnded = expectation(description: "Pro off after the refund of \(productID)")
        let proWatch = proStatus.$isPaid.filter { !$0 }.first().sink { _ in
            proOff = (Date(), ManagerLog.read(after: purchaseLog).receivedRevocation(of: transaction.id))
            proEnded.fulfill()
        }
        defer { proWatch.cancel() }
        let report = {
            let published = scans.filter { $0.at >= refundedAt }.map {
                String(format: "%.1fs:%@", $0.at.timeIntervalSince(refundedAt), $0.refundable.map(String.init) ?? "nil")
            }
            return "Transaction.updates delivered \(delivered.summary); published scans after the refund: "
                + "\(published.isEmpty ? "none" : published.joined(separator: ", ")); \(reader.summary)"
        }

        // Apple grants the refund: the transaction is revoked. No scan asked from here on.
        try session.refundTransaction(identifier: UInt(transaction.id))

        // First StoreKit's part, under the watchdog, then the app's, on its own clock.
        try await Self.waitUntil("the listener receives the refund of \(productID)",
                                 within: Self.deliveryWatchdog, report: report) {
            ManagerLog.read(after: purchaseLog).receivedRevocation(of: transaction.id)
        }
        let receivedAt = Date()
        let outcome = await XCTWaiter().fulfillment(of: [proEnded], timeout: Self.appBudget)
        reader.stop()
        guard outcome == .completed, let proOff else {
            XCTFail(String(format: "Pro still on %.0f s after the listener received the refund of %@. ",
                           Date().timeIntervalSince(receivedAt), productID) + report(), file: file, line: line)
            return
        }
        // Zero when Pro was already off at the first look at the log, 100 ms apart.
        let appTook = max(0, proOff.at.timeIntervalSince(receivedAt))
        print(String(format: "REFUND-TIMING %@: received within %.1f s of the refund, Pro off %.1f s later; ",
                     productID, receivedAt.timeIntervalSince(refundedAt), appTook) + report())
        XCTAssertTrue(proOff.afterRevocation, "Pro ended before the listener had the refund. \(report())",
                      file: file, line: line)
        XCTAssertLessThanOrEqual(appTook, Self.appBudget, report(), file: file, line: line)
        XCTAssertFalse(proStatus.isProActive, "no trial in this test, so nothing else grants Pro",
                       file: file, line: line)
        XCTAssertEqual(manager.ownership, ProOwnership.none, file: file, line: line)
        XCTAssertNil(manager.refundableTransactionID, "a revoked purchase offers no refund",
                     file: file, line: line)
        XCTAssertFalse(AppGroup.defaults.bool(forKey: SharedKeys.proActive),
                       "the keyboard would still read Pro", file: file, line: line)

        // Lets the refund's last updates through before the manager goes, so none reaches
        // the next test. Nothing is asserted: the verdict is already in.
        _ = await Self.holds(within: Self.purchaseBudget) { scansAreOver(purchaseLog.scans + updatesPerChange) }
        // Swift may release the manager, and its listeners, after its last use.
        withExtendedLifetime(manager) {}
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

    /// Polls `condition` every 100 ms, and ends the test if it still fails after `limit`.
    /// The failure is recorded here, with the log, and not left to the thrown error: XCTest
    /// reported the reader's `CancellationError` in its place.
    private static func waitUntil(_ what: String, within limit: TimeInterval,
                                  report: () -> String = { "" },
                                  _ condition: () async -> Bool) async throws {
        guard await !holds(within: limit, condition) else { return }
        XCTFail("timed out after \(Int(limit)) s: \(what). \(report())\n\(ManagerLog.read().text)")
        throw TimedOut()
    }

    /// Whether `condition` holds before `limit`, looked at every 100 ms.
    private static func holds(within limit: TimeInterval, _ condition: () async -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(limit)
        while await !condition() {
            guard Date() < deadline, (try? await Task.sleep(for: .milliseconds(100))) != nil else { return false }
        }
        return true
    }

    private struct TimedOut: Error {}
}

/// What `SubscriptionManager` logged to this test's own log file.
private struct ManagerLog {
    private let lines: [String]

    /// - Parameter earlier: drops the lines already in this one; the log only grows.
    static func read(after earlier: ManagerLog? = nil) -> ManagerLog {
        let lines = PersistentLog.read().split(separator: "\n").map(String.init)
            .filter { $0.contains("component=storeKit ") }
        return ManagerLog(lines: Array(lines.dropFirst(earlier?.lines.count ?? 0)))
    }

    func receivedPurchase(of id: UInt64) -> Bool {
        lines.contains { isTransactionUpdate($0, of: id) && $0.contains(" revoked=none") }
    }

    /// The transaction itself with its revocation date or, for a subscription, the group's
    /// status turned to revoked: a session holds a single subscription, so it is this one.
    func receivedRevocation(of id: UInt64) -> Bool {
        let revokedStatus = "state=\(Product.SubscriptionInfo.RenewalState.revoked.rawValue) "
        return lines.contains {
            (isTransactionUpdate($0, of: id) && !$0.contains(" revoked=none"))
                || ($0.contains("action=subscriptionStatusUpdate ") && $0.contains(revokedStatus))
        }
    }

    var text: String { lines.joined(separator: "\n") }
    var receivedStatus: Bool { count(of: "subscriptionStatusUpdate") > 0 }
    /// Each scan logs this once, when it has read the entitlements, before it publishes or
    /// is superseded.
    var scans: Int { count(of: "entitlementScan") }
    var supersededScans: Int { count(of: "entitlementScanSuperseded") }

    private func isTransactionUpdate(_ line: String, of id: UInt64) -> Bool {
        line.contains("action=transactionUpdate ") && line.contains(" id=\(id) ")
    }

    /// Equal lines in a row are written once, then as one line ending in `repeated=N`.
    private func count(of action: String) -> Int {
        lines.filter { $0.contains("action=\(action) ") }.reduce(0) { total, line in
            total + (line.components(separatedBy: " repeated=").dropFirst().last.flatMap { Int($0) } ?? 1)
        }
    }
}

/// Reads StoreKit every second, to release a delivery it holds back (see the test's
/// comment), and keeps the last answer for a failure message. Reads only: nothing here
/// reaches the manager. The first read comes after a second, so a delivery that needed
/// none is seen as such in the report.
@MainActor
private final class StoreKitReader {
    private var task: Task<Void, Error>?
    private var completed = 0
    private var last: String?

    init(productID: String) {
        task = Task { [weak self] in
            while true {
                try await Task.sleep(for: .seconds(1))
                let answer = await Self.read(productID)
                self?.completed += 1
                self?.last = answer
            }
        }
    }

    func stop() { task?.cancel() }

    var summary: String { "StoreKit reads: \(completed), last: \(last ?? "none completed")" }

    private static func read(_ productID: String) async -> String {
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
